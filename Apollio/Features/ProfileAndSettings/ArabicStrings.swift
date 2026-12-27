//
//  ArabicStrings.swift
//  Apollio
//
//  Created by Zahra on 15/12/2026.
//
//  English text → Arabic text, for the Settings screens (admin and player), Change Password,
//  Delete Account, Report a problem, Bad Words and the profile.
//  To translate another screen: write L("...") around its texts and add the pair here.
//

import Foundation

enum ArabicStrings {
    static let translations: [String: String] = [
        // MARK: Settings (admin + player)
        "Settings": "الإعدادات",
        "ADMIN": "المشرف",
        "PLAYER": "لاعب",
        "SHARED": "مشترك",
        "Account": "الحساب",
        "Administrator": "مشرف",
        "Email": "البريد الإلكتروني",
        "Change password": "تغيير كلمة المرور",
        "Notifications": "الإشعارات",
        "Notification": "الإشعارات",
        "New reports": "البلاغات الجديدة",
        "Alert when something is reported": "تنبيه عند الإبلاغ عن شيء ما",
        "Moderation": "الإشراف",
        "Bad words list": "قائمة الكلمات المحظورة",
        "Let the word filter report offensive words": "السماح لمرشّح الكلمات بالإبلاغ عن الكلمات المسيئة",
        "It files reports like a player": "يقدّم البلاغات مثل اللاعب",
        "App": "التطبيق",
        "Language": "اللغة",
        "Theme": "المظهر",
        "Text size": "حجم النص",
        "Support": "الدعم",
        "Report a problem": "الإبلاغ عن مشكلة",
        "About": "حول",
        "Version": "الإصدار",
        "Log out": "تسجيل الخروج",
        "Log Out": "تسجيل الخروج",
        "Delete account": "حذف الحساب",
        "Log out of the admin panel?": "هل تريد تسجيل الخروج من لوحة المشرف؟",
        "Log out of Apollio?": "هل تريد تسجيل الخروج من Apollio؟",
        "Couldn't load your profile. Pull down to try again.": "تعذّر تحميل ملفك الشخصي. اسحب للأسفل للمحاولة مرة أخرى.",
        "word": "كلمة",
        "words": "كلمات",

        // Theme / text size / invite choices
        "System (Default)": "النظام (افتراضي)",
        "Dark": "داكن",
        "Light": "فاتح",
        "Small": "صغير",
        "Default": "افتراضي",
        "Large": "كبير",
        "Everyone": "الجميع",
        "Friends only": "الأصدقاء فقط",
        "Nobody": "لا أحد",

        // Player settings
        "Sound": "الصوت",
        "Sound effects": "المؤثرات الصوتية",
        "Answers and countdown": "الإجابات والعدّ التنازلي",
        "Background music": "موسيقى الخلفية",
        "During challenges": "أثناء التحديات",
        "Streak reminders": "تذكيرات السلسلة",
        "Daily nudge to keep your streak": "تنبيه يومي للحفاظ على سلسلتك",
        "Challenge invites": "دعوات التحدي",
        "When a friend invites you": "عندما يدعوك صديق",
        "Privacy & appearance": "الخصوصية والمظهر",
        "Who can invite me": "من يمكنه دعوتي",

        // MARK: Profile + picture
        "Profile": "الملف الشخصي",
        "Admin": "المشرف",
        "Full name": "الاسم الكامل",
        "Enter your full name": "أدخل اسمك الكامل",
        "Username": "اسم المستخدم",
        "Save changes": "حفظ التغييرات",
        "Save Changes": "حفظ التغييرات",
        "Profile saved": "تم حفظ الملف الشخصي",
        "Your changes were saved.": "تم حفظ تغييراتك.",
        "OK": "حسنًا",
        "Cancel": "إلغاء",
        "Couldn't load your profile. Go back and try again.": "تعذّر تحميل ملفك الشخصي. ارجع وحاول مرة أخرى.",
        "Change profile picture": "تغيير صورة الملف الشخصي",
        "Use this picture": "استخدام هذه الصورة",
        "Camera": "الكاميرا",
        "Photo Album": "ألبوم الصور",
        "Not available on this device": "غير متاح على هذا الجهاز",
        "New picture selected. Tap the check mark to use it.": "تم اختيار صورة جديدة. اضغط على علامة الصح لاستخدامها.",
        "Full name is required": "الاسم الكامل مطلوب",
        "Use 3 to 20 letters, numbers or underscores": "استخدم من 3 إلى 20 حرفًا أو رقمًا أو شرطة سفلية",
        "Something went wrong. Please try again.": "حدث خطأ ما. حاول مرة أخرى.",

        // MARK: Bad words
        "Bad Words": "الكلمات المحظورة",
        "Bad Words List": "قائمة الكلمات المحظورة",
        "Write the words you want the word filter to hide and report when players write them.": "اكتب الكلمات التي تريد أن يخفيها مرشّح الكلمات ويبلّغ عنها عندما يكتبها اللاعبون.",
        "Couldn't load the list. Go back and try again.": "تعذّر تحميل القائمة. ارجع وحاول مرة أخرى.",
        "Write one word on each line": "اكتب كلمة واحدة في كل سطر",
        "Bad words, one word on each line": "الكلمات المحظورة، كلمة واحدة في كل سطر",
        "List saved": "تم حفظ القائمة",
        "The bad words list was updated.": "تم تحديث قائمة الكلمات المحظورة.",

        // MARK: Report a problem
        "Write a problem you are facing for the customer service.": "اكتب المشكلة التي تواجهها لخدمة العملاء.",
        "To:": "إلى:",
        "From:": "من:",
        "Write your letter...": "اكتب رسالتك...",
        "Your message": "رسالتك",
        "Send": "إرسال",
        "Message sent": "تم إرسال الرسالة",
        "Thank you. Customer service will get back to you by email.": "شكرًا لك. ستتواصل معك خدمة العملاء عبر البريد الإلكتروني.",
        "Write your message first": "اكتب رسالتك أولاً",
        "Attach a picture": "إرفاق صورة",
        "Take a picture": "التقاط صورة",
        "Camera isn't available on this device": "الكاميرا غير متاحة على هذا الجهاز",
        "You can attach up to 3 pictures.": "يمكنك إرفاق 3 صور كحد أقصى.",
        "Attached picture": "صورة مرفقة",
        "Remove picture": "إزالة الصورة",

        // MARK: Change password
        "Change Password": "تغيير كلمة المرور",
        "Choose a new password": "اختر كلمة مرور جديدة",
        "Current password": "كلمة المرور الحالية",
        "Enter current password": "أدخل كلمة المرور الحالية",
        "New password": "كلمة المرور الجديدة",
        "Enter new password": "أدخل كلمة المرور الجديدة",
        "Confirm new password": "تأكيد كلمة المرور الجديدة",
        "Re-enter new password": "أعد إدخال كلمة المرور الجديدة",
        "Update password": "تحديث كلمة المرور",
        "Forgot password?": "نسيت كلمة المرور؟",
        "Password updated": "تم تحديث كلمة المرور",
        "Use your new password the next time you log in.": "استخدم كلمة مرورك الجديدة عند تسجيل الدخول في المرة القادمة.",
        "Please enter your current password": "الرجاء إدخال كلمة المرور الحالية",
        "Enter a new password": "أدخل كلمة مرور جديدة",
        "Use at least 8 characters with a number": "استخدم 8 أحرف على الأقل مع رقم",
        "Choose a different password": "اختر كلمة مرور مختلفة",
        "Passwords don't match": "كلمتا المرور غير متطابقتين",
        "Current password is incorrect": "كلمة المرور الحالية غير صحيحة",

        // MARK: Delete account
        "Delete Account": "حذف الحساب",
        "Confirm your password": "أكّد كلمة المرور",
        "Enter your password to permanently delete your account.": "أدخل كلمة المرور لحذف حسابك نهائيًا.",
        "Password": "كلمة المرور",
        "Enter password": "أدخل كلمة المرور",
        "Enter your password to continue": "أدخل كلمة المرور للمتابعة",
        "That password is incorrect": "كلمة المرور غير صحيحة"
    ]
}
