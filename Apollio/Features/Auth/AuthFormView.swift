//
//  AuthFormView.swift
//  Apollio
//
//  Created by Zainab Nooh on 10/12/2026.
//

import SwiftUI

/// Login and Sign Up as one screen (Figma: Login, SignUp and their error states).
/// Switching between them keeps the header and card in place: only the text and
/// fields change, and the card grows or shrinks downward to fit.
/// Logic stays in LoginViewModel and SignUpViewModel.
struct AuthFormView: View {
    enum Mode {
        case login, signUp
    }

    /// Every field on either form. Login uses only `.email` and `.password`.
    fileprivate enum Field: Hashable {
        case fullName, email, password, confirmPassword
    }

    private let session: SessionManager
    /// Receives the email typed so far, so Forgot Password can pre-fill it.
    private let onForgotPassword: (String) -> Void
    private let onAdminLogin: () -> Void
    private let onSignUpSuccess: () -> Void

    @State private var mode: Mode
    @State private var loginViewModel: LoginViewModel
    @State private var signUpViewModel: SignUpViewModel
    /// Which field has the cursor. Passed to each AppTextField through `focus(_:)`.
    @State private var focusedField: Field?
    @State private var supportRequest: SupportRequest?

    init(mode: Mode,
         session: SessionManager,
         onForgotPassword: @escaping (String) -> Void = { _ in },
         onAdminLogin: @escaping () -> Void = {},
         onSignUpSuccess: @escaping () -> Void = {}) {
        self.session = session
        self.onForgotPassword = onForgotPassword
        self.onAdminLogin = onAdminLogin
        self.onSignUpSuccess = onSignUpSuccess
        _mode = State(initialValue: mode)
        _loginViewModel = State(initialValue: LoginViewModel(session: session))
        _signUpViewModel = State(initialValue: SignUpViewModel(session: session, onSuccess: onSignUpSuccess))
    }

    private var isLogin: Bool { mode == .login }
    private var authError: String? { isLogin ? loginViewModel.authError : signUpViewModel.authError }
    private var isLoading: Bool { isLogin ? loginViewModel.isLoading : signUpViewModel.isLoading }

    var body: some View {
        // regularMaxHeight + the Spacer keep the header at the same place on iPad too,
        // so the card only grows downward when switching forms.
        AdaptiveScrollView(maxWidth: AppLayout.maxFormWidth,
                           regularMaxHeight: AppLayout.maxRegularContentHeight) {
            VStack(spacing: AppSpacing.large) {
                ScreenHeader(title: isLogin ? L("Log in to your account") : L("Create your account"))

                VStack(spacing: AppSpacing.small) {
                    formCard

                    if isLogin {
                        AppLinkButton(title: L("Forgot Password?")) {
                            focusedField = nil
                            onForgotPassword(InputValidator.trimmed(loginViewModel.email))
                        }
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .transition(.opacity)
                    }
                }

                if let authError {
                    VStack(spacing: 0) {
                        ErrorBanner(message: authError)
                        // Suspended or removed: offer an appeal by email.
                        if isLogin, let blocked = loginViewModel.blockedAccountError {
                            AppLinkButton(prefix: L("Think this is a mistake?"), title: L("Contact Support")) {
                                focusedField = nil
                                supportRequest = .appeal(for: blocked, accountEmail: loginViewModel.email)
                            }
                            .accessibilityHint(L("Opens an email to Apollio Support"))
                            // The link's 44 pt tap area already adds space above the Login button.
                            .padding(.bottom, -AppSpacing.small)
                        }
                    }
                    // Forgot Password's 44 pt tap area adds about 13 pt below its text, so this brings
                    // the visible gap to about 18 pt instead of 37 pt.
                    .padding(.top, isLogin ? -(AppSpacing.medium + 2) : 0)
                    .transition(.opacity)
                }

                VStack(spacing: AppSpacing.small) {
                    PrimaryButton(title: isLogin ? L("Login") : L("Create account"), action: submit)

                    AppLinkButton(prefix: isLogin ? L("Don’t have an account?") : L("Already have an account?"),
                                  title: isLogin ? L("Sign Up") : L("Login"),
                                  action: switchMode)
                }

                if isLogin {
                    AppLinkButton(title: L("Login as Administrator"), action: onAdminLogin)
                        .transition(.opacity)
                }

                Spacer(minLength: 0)
            }
            .animation(.easeOut(duration: 0.2), value: authError)
        }
        .appScreenBackground()
        .appNavigationBar(isLogin ? "Login" : "Sign Up")
        .loadingOverlay(isLoading, message: isLogin ? L("Checking your details…") : L("Creating your account…"))
        .contactSupport($supportRequest)
    }

    // MARK: Form

    /// Email and password stay in the same place in both modes; Sign Up adds
    /// Full name above them and Confirm password below.
    private var formCard: some View {
        AppCard {
            VStack(spacing: AppSpacing.medium) {
                if !isLogin {
                    AppTextField(title: L("Full name"), placeholder: L("Enter full name"),
                                 text: $signUpViewModel.fullName, errorMessage: signUpViewModel.fullNameError,
                                 autocapitalization: .words, isFocused: focus(.fullName))
                        .textContentType(.name)
                        .submitLabel(.next)
                        .onSubmit { focusedField = .email }
                        .transition(.opacity)
                }

                AppTextField(title: L("Email address"),
                             placeholder: isLogin ? L("Enter email address") : L("Enter your email address"),
                             text: isLogin ? $loginViewModel.email : $signUpViewModel.email,
                             errorMessage: isLogin ? loginViewModel.emailError : signUpViewModel.emailError,
                             isInvalid: isLogin && loginViewModel.highlightsFields,
                             keyboard: .emailAddress, isFocused: focus(.email))
                    // Sign Up avoids .username / .newPassword: without an associated domain,
                    // iOS's "Strong Password" AutoFill opens and corrupts typing (on iPad it
                    // copies the first key into Confirm and drops the rest). Plain email and
                    // no content type on the passwords avoids it.
                    // Revisit when Firebase + associated domains are set up.
                    .textContentType(isLogin ? .username : .emailAddress)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .password }

                AppTextField(title: L("Password"),
                             placeholder: isLogin ? L("Enter password") : L("Enter your password"),
                             text: isLogin ? $loginViewModel.password : $signUpViewModel.password,
                             isSecure: true,
                             errorMessage: isLogin ? loginViewModel.passwordError : signUpViewModel.passwordError,
                             isInvalid: isLogin && loginViewModel.highlightsFields,
                             isFocused: focus(.password))
                    .textContentType(isLogin ? .password : nil)
                    .submitLabel(isLogin ? .go : .next)
                    .onSubmit {
                        if isLogin { submit() } else { focusedField = .confirmPassword }
                    }

                if !isLogin {
                    AppTextField(title: L("Confirm password"), placeholder: L("Re-enter your password"),
                                 text: $signUpViewModel.confirmPassword, isSecure: true,
                                 errorMessage: signUpViewModel.confirmPasswordError,
                                 isFocused: focus(.confirmPassword))
                        .textContentType(nil)
                        .submitLabel(.join)
                        .onSubmit(submit)
                        .transition(.opacity)
                }
            }
        }
    }

    // MARK: Actions

    /// Switches between Login and Sign Up in place. The email typed so far is kept;
    /// everything else (passwords, errors) starts fresh.
    private func switchMode() {
        focusedField = nil
        let email = isLogin ? loginViewModel.email : signUpViewModel.email

        withAnimation(.smooth(duration: 0.35)) {
            if isLogin {
                signUpViewModel = SignUpViewModel(session: session, onSuccess: onSignUpSuccess)
                signUpViewModel.email = email
                mode = .signUp
            } else {
                loginViewModel = LoginViewModel(session: session)
                loginViewModel.email = email
                mode = .login
            }
        }
    }

    /// Hides the keyboard, then logs in or signs up. If a field is invalid, the cursor moves to it.
    private func submit() {
        focusedField = nil
        Task {
            if isLogin {
                focusedField = await loginViewModel.login().map(Field.init)
            } else {
                focusedField = await signUpViewModel.signUp().map(Field.init)
            }
        }
    }

    /// True while `field` has the cursor; setting it moves the cursor.
    private func focus(_ field: Field) -> Binding<Bool> {
        Binding(
            get: { focusedField == field },
            set: { isFocused in
                if isFocused {
                    focusedField = field
                } else if focusedField == field {
                    focusedField = nil
                }
            }
        )
    }
}

// MARK: - Mapping the view models' fields to this screen's fields

private extension AuthFormView.Field {
    init(_ field: LoginViewModel.Field) {
        switch field {
        case .email: self = .email
        case .password: self = .password
        }
    }

    init(_ field: SignUpViewModel.Field) {
        switch field {
        case .fullName: self = .fullName
        case .email: self = .email
        case .password: self = .password
        case .confirmPassword: self = .confirmPassword
        }
    }
}

#Preview("Login – Light") {
    NavigationStack { AuthFormView(mode: .login, session: .preview) }.preferredColorScheme(.light)
}
#Preview("Sign Up – Dark") {
    NavigationStack { AuthFormView(mode: .signUp, session: .preview) }.preferredColorScheme(.dark)
}
