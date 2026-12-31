//
//  ArabicPatterns.swift
//  Apollio
//
//  Texts that contain changing parts (numbers, names) can't be listed one by one in ArabicStrings.
//  Each line here is a pattern: the English sentence with a gap (%@) for every changing part,
//  and the Arabic sentence with {1}, {2}… where those parts go back in.
//  {1:t} means "translate that part as well" (for example a status word).
//  Names, emails and passwords are never listed, so they always stay as typed.
//
//  How to add one:   ("Hello %@", "مرحبًا {1}"),
//  N = the gap is a number, T = the gap is any text. The kinds string has one letter per gap.
//

import Foundation

enum ArabicPatterns {
    static let list: [(en: String, ar: String, kinds: String)] = [
        ("Reach level %@", "الوصول إلى المستوى {1}", "N"),
        ("Win %@ challenges", "الفوز في {1} تحديات", "N"),
        ("%@ question", "سؤال واحد", "N"),
        ("%@ questions", "{1} أسئلة", "N"),
        ("%@ question added", "تمت إضافة سؤال واحد", "N"),
        ("%@ questions added", "تمت إضافة {1} أسئلة", "N"),
        ("Question %@ of %@", "السؤال {1} من {2}", "NN"),
        ("QUESTION %@ OF %@", "السؤال {1} من {2}", "NN"),
        ("%@ seconds", "{1} ثانية", "N"),
        ("%@ seconds left", "متبقي {1} ثانية", "N"),
        ("%@s", "{1} ث", "N"),
        ("%@s each", "{1} ث لكل سؤال", "N"),
        ("Resend email in %@s", "إعادة إرسال البريد خلال {1} ث", "N"),
        ("Use at least %@ characters with a number", "استخدم {1} أحرف على الأقل مع رقم", "N"),
        ("Use %@ characters or fewer", "استخدم {1} حرفًا أو أقل", "N"),
        ("Reason: %@", "السبب: {1}", "T"),
        ("%@ has begun. Open Apollio to answer the first question.", "بدأ {1}. افتح أبولّو للإجابة عن السؤال الأول.", "T"),
        ("Still in %@?", "هل ما زلت في {1}؟", "T"),
        ("There's no email app set up on this device. Write to %@ from any email app.", "لا يوجد تطبيق بريد إلكتروني على هذا الجهاز. اكتب إلى {1} من أي تطبيق بريد إلكتروني.", "T"),
        ("Left · %@", "غادر · {1:t}", "T"),
        ("last question %@, plus %@, left the challenge", "السؤال الأخير {1:t}، بزيادة {2}، غادر التحدي", "TN"),
        ("last question %@, plus %@", "السؤال الأخير {1:t}، بزيادة {2}", "TN"),
        ("last question %@", "السؤال الأخير {1:t}", "T"),
        ("%@/%@ correct", "{1}/{2} صحيحة", "NN"),
        ("%@ of %@ correct", "{1} من {2} صحيحة", "NN"),
        ("Level %@", "المستوى {1}", "N"),
        ("level %@", "المستوى {1}", "N"),
        ("%@ XP", "{1} نقطة خبرة", "N"),
        ("+%@ XP", "+{1} نقطة خبرة", "N"),
        ("+%@ XP earned", "+{1} نقطة خبرة مكتسبة", "N"),
        ("%@ XP to Level %@", "{1} نقطة خبرة للوصول إلى المستوى {2}", "NN"),
        ("%@ of 1 challenge completed", "{1} من تحدٍّ واحد مكتمل", "N"),
        ("%@ of %@", "{1} من {2}", "NN"),
        ("#%@ of %@", "#{1} من {2}", "NN"),
        ("@%@ · Level %@", "@{1} · المستوى {2}", "TN"),
        ("New badge: %@", "شارة جديدة: {1:t}", "T"),
        ("Level %@ reached!", "تم الوصول إلى المستوى {1}!", "N"),
        ("%@ badge", "شارة {1:t}", "T"),
        ("Earned. %@", "تم الحصول عليها. {1:t}", "T"),
        ("%@ quiz", "اختبار واحد", "N"),
        ("%@ quizzes", "{1} اختبارات", "N"),
        ("%@ live challenge", "تحدٍّ مباشر واحد", "N"),
        ("%@ live challenges", "{1} تحديات مباشرة", "N"),
        ("%@ challenge", "تحدٍّ واحد", "N"),
        ("%@ challenges", "{1} تحديات", "N"),
        ("%@ draft", "مسودة واحدة", "N"),
        ("%@ drafts", "{1} مسودات", "N"),
        ("%@ tournament", "بطولة واحدة", "N"),
        ("%@ tournaments", "{1} بطولات", "N"),
        ("%@ player", "لاعب واحد", "N"),
        ("%@ players", "{1} لاعبين", "N"),
        ("%@ play", "تشغيل واحد", "N"),
        ("%@ plays", "{1} مرات تشغيل", "N"),
        ("%@ word", "كلمة واحدة", "N"),
        ("%@ words", "{1} كلمات", "N"),
        ("%@ ready", "{1} جاهز", "N"),
        ("%@ waiting", "{1} بانتظار المراجعة", "N"),
        ("%@ generated", "تم إنشاء {1}", "N"),
        ("caught by the word filter: %@", "تم رصدها بواسطة مرشح الكلمات: {1:t}", "T"),
        ("%@ players: %@", "{1} لاعبين: {2:t}", "NT"),
        ("Reported by %@ player", "تم الإبلاغ من قبل لاعب واحد", "T"),
        ("Reported by %@ players", "تم الإبلاغ من قبل {1} لاعبين", "T"),
        ("Open (%@)", "مفتوحة ({1})", "N"),
        ("%@ quiz uses it. Move it to another category first or it will get deleted.", "يستخدم هذه الفئة {1}. انقله إلى فئة أخرى أولًا وإلا سيتم حذفه.", "N"),
        ("%@ quizzes use it. Move them to another category first or they will get deleted.", "تستخدم هذه الفئة {1}. انقلها إلى فئة أخرى أولًا وإلا سيتم حذفها.", "N"),
        ("Option %@", "الخيار {1}", "T"),
        ("Option %@ can't be empty", "لا يمكن ترك الخيار {1} فارغًا", "T"),
        ("Enter option %@", "أدخل الخيار {1}", "T"),
        ("Delete this %@?", "حذف {1:t}؟", "T"),
        ("Quiz: %@", "الاختبار: {1}", "T"),
        ("Your warning was sent to %@.", "تم إرسال تحذيرك إلى {1}.", "T"),
        ("%@ is now suspended. They got a message, and they can't play or create quizzes until you unsuspend them.", "تم تعليق {1} الآن. وصلتهم رسالة، ولا يمكنهم اللعب أو إنشاء الاختبارات حتى تلغي التعليق.", "T"),
        ("%@ can play and create quizzes again. They got a message about it.", "يمكن لـ {1} اللعب وإنشاء الاختبارات من جديد. وصلتهم رسالة بذلك.", "T"),
        ("We've sent a password reset link to\n**%@**", "أرسلنا رابط إعادة تعيين كلمة المرور إلى\n**{1}**", "T"),
        ("%@ of %@ players are ready.", "{1} من {2} لاعبين جاهزون.", "NN"),
        ("%@/%@ ready", "{1}/{2} جاهز", "NN"),
        ("Waiting for %@ more player to be ready. At least %@ ready players are needed.", "بانتظار لاعب آخر ليكون جاهزًا. يلزم {2} لاعبين جاهزين على الأقل.", "NN"),
        ("Waiting for %@ more players to be ready. At least %@ ready players are needed.", "بانتظار {1} لاعبين آخرين ليكونوا جاهزين. يلزم {2} لاعبين جاهزين على الأقل.", "NN"),
        ("%@ player isn't ready yet. You can still start.", "لاعب واحد ليس جاهزًا بعد. يمكنك البدء رغم ذلك.", "N"),
        ("%@ players aren't ready yet. You can still start.", "{1} لاعبين ليسوا جاهزين بعد. يمكنك البدء رغم ذلك.", "N"),
        ("Join my Apollio challenge “%@” with the code %@.", "انضم إلى تحدّيي في أبولّو “{1}” باستخدام الرمز {2}.", "TT"),
        ("At least %@ players must be ready to start.", "يجب أن يكون {1} لاعبين جاهزين على الأقل للبدء.", "N"),
        ("Completed %@", "اكتمل في {1}", "T"),
        ("Created %@", "أُنشئ في {1}", "T"),
        ("Edited %@", "عُدّل {1}", "T"),
        ("%@–%@ players, not counting you", "{1}–{2} لاعبين، دون احتسابك", "NN"),
        ("You've already chosen %@ challenges", "لقد اخترت {1} تحديات بالفعل", "N"),
        ("Choose at least %@ challenges", "اختر {1} تحديات على الأقل", "N"),
        ("%@ of %@ player answered", "أجاب {1} من {2} لاعب", "NN"),
        ("%@ of %@ players answered", "أجاب {1} من {2} لاعبين", "NN"),
        ("%@ player hasn't answered yet.", "لم يُجب {1} لاعب بعد.", "N"),
        ("%@ players haven't answered yet.", "لم يُجب {1} لاعبين بعد.", "N"),
        ("%@ player left the challenge", "غادر لاعب واحد التحدي", "N"),
        ("%@ players left the challenge", "غادر {1} لاعبين التحدي", "N"),
        ("Standings after question %@", "الترتيب بعد السؤال {1}", "N"),
        ("Players will be taken directly to results. %@", "سيتم نقل اللاعبين مباشرة إلى النتائج. {1:t}", "T"),
        ("“%@” and its overall leaderboard will be gone for everyone. The challenges and their own results stay.", "سيتم حذف “{1}” ولوحة الصدارة الإجمالية الخاصة به للجميع. تبقى التحديات ونتائجها.", "T"),
        ("Challenges were removed by an administrator and fewer than %@ are left, so it can't continue and has no winner.%@", "حذف المشرف بعض التحديات وبقي أقل من {1}، لذلك لا يمكن المتابعة وليس هناك فائز. {2:t}", "NT"),
        ("The challenge that's left still works as a normal challenge.", "لا يزال التحدي المتبقي يعمل كتحدٍّ عادي.", ""),
        ("Players join this challenge's lobby. Start it once at least %@ are ready.", "ينضم اللاعبون إلى ردهة هذا التحدي. ابدأه عندما يكون {1} على الأقل جاهزين.", "N"),
        ("No %@ challenges", "لا توجد تحديات {1:t}", "T"),
        ("Challenges that are %@ appear here.", "تظهر هنا التحديات التي حالتها {1:t}.", "T"),
        ("“%@” will close for everyone in the lobby and its code will stop working. The quiz isn't affected.", "سيُغلق “{1}” للجميع في الردهة وسيتوقف رمزه عن العمل. لا يتأثر الاختبار.", "T"),
        ("“%@” will stop for everyone and no results will be saved. To keep the results, open it and tap End Challenge instead.", "سيتوقف “{1}” للجميع ولن يتم حفظ أي نتائج. للاحتفاظ بالنتائج، افتحه واضغط على إنهاء التحدي بدلًا من ذلك.", "T"),
        ("“%@” will be deleted. The quiz isn't affected.", "سيتم حذف “{1}”. لا يتأثر الاختبار.", "T"),
        ("“%@” is part of the tournament “%@”, and its points count towards the overall leaderboard. Delete the tournament first, then you can delete this challenge.", "“{1}” جزء من البطولة “{2}”، وتُحتسب نقاطه في لوحة الصدارة الإجمالية. احذف البطولة أولًا، ثم يمكنك حذف هذا التحدي.", "TT"),
        ("We couldn't check whether this challenge is in a tournament, so it wasn't deleted. %@", "تعذّر التحقق مما إذا كان هذا التحدي ضمن بطولة، لذلك لم يتم حذفه. {1:t}", "T"),
        ("No quizzes match “%@”. Try a different name.", "لا توجد اختبارات تطابق “{1}”. جرّب اسمًا آخر.", "T"),
        ("No quiz title matches “%@”.", "لا يوجد عنوان اختبار يطابق “{1}”.", "T"),
        ("by %@", "بواسطة {1}", "T"),
        ("Fewer than %@ challenges left", "بقي أقل من {1} تحديات", "N"),
        ("Winner: %@", "الفائز: {1}", "T"),
        ("Winners: %@", "الفائزون: {1}", "T"),
        ("Live now: Challenge %@", "مباشر الآن: التحدي {1}", "T"),
        ("Next: Challenge %@", "التالي: التحدي {1}", "T"),
        ("Welcome back, %@! Join, host or create.", "أهلًا بعودتك يا {1}! انضم أو استضف أو أنشئ.", "T"),
        ("Welcome back, %@!", "أهلًا بعودتك يا {1}!", "T"),
        ("Couldn't generate questions. %@", "تعذّر إنشاء الأسئلة. {1:t}", "T"),
        ("Couldn't redo the question. %@", "تعذّر إعادة إنشاء السؤال. {1:t}", "T"),
        ("Question %@ is incomplete", "السؤال {1} غير مكتمل", "N"),
        ("Correct answer · %@", "الإجابة الصحيحة · {1}", "T"),
        ("Answer: %@", "الإجابة: {1}", "T"),
        ("STEP %@ OF %@", "الخطوة {1} من {2}", "NN"),
        ("Step %@ of %@", "الخطوة {1} من {2}", "NN"),
        ("This will permanently delete “%@”. This can't be undone.", "سيتم حذف “{1}” نهائيًا. لا يمكن التراجع عن ذلك.", "T"),
        ("%@ (copy)", "{1} (نسخة)", "T"),
        ("Add %@ question", "إضافة سؤال واحد", "N"),
        ("Add %@ questions", "إضافة {1} أسئلة", "N"),
        ("Play my quiz “%@” on Apollio! Use the code %@ to open it.", "العب اختباري “{1}” على أبولّو! استخدم الرمز {2} لفتحه.", "TT"),
        ("Published · %@", "تم النشر · {1:t}", "T"),
        ("You placed #%@", "حصلت على المركز #{1}", "N"),
        ("%@/%@ players", "{1}/{2} لاعبين", "NN"),
        ("%@ (You)", "{1} (أنت)", "T"),
        ("Play challenge %@", "العب التحدي {1}", "N"),
        ("Challenge %@", "التحدي {1}", "N"),
        ("After challenge %@", "بعد التحدي {1}", "N"),
        ("Hosted by %@", "استضافه {1}", "T"),
        ("Created By %@", "أنشأه {1}", "T"),
        ("Your “%@” has been changed or removed by the admins.", "تم تغيير “{1}” الخاص بك أو إزالته من قبل المشرفين.", "T"),
        ("Welcome back, %@", "أهلًا بعودتك، {1}", "T"),
    ]

    private struct Compiled {
        let regex: NSRegularExpression
        let ar: String
        let weight: Int
    }

    private static let compiled: [Compiled] = {
        var result: [Compiled] = []
        for item in list {
            let parts = item.en.components(separatedBy: "%@")
            let letters = Array(item.kinds)
            var pattern = "^"
            for (i, part) in parts.enumerated() {
                pattern += NSRegularExpression.escapedPattern(for: part)
                if i < parts.count - 1 {
                    pattern += (i < letters.count && letters[i] == "N") ? "(\\d[\\d,.\u{066C}\u{066B}]*)" : "(.+?)"
                }
            }
            pattern += "$"
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators]) else { continue }
            result.append(Compiled(regex: regex, ar: item.ar, weight: parts.joined().count))
        }
        // The most specific (longest fixed text) first.
        return result.sorted { $0.weight > $1.weight }
    }()

    /// The dictionary again, with the capital letters ignored.
    private static let lowerCased: [String: String] = {
        var map: [String: String] = [:]
        for (key, value) in ArabicStrings.translations where map[key.lowercased()] == nil {
            map[key.lowercased()] = value
        }
        return map
    }()

    /// English with changing parts → Arabic. Returns the text unchanged when nothing matches.
    static func translate(_ text: String, depth: Int = 0) -> String {
        if let exact = ArabicStrings.translations[text] { return exact }
        guard depth < 5, !text.isEmpty else { return text }

        // Spaces at the start or end are kept as they are.
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        if trimmed != text, !trimmed.isEmpty {
            let lead = String(text.prefix(while: { $0 == " " }))
            let tail = String(text.reversed().prefix(while: { $0 == " " }))
            return lead + translate(trimmed, depth: depth + 1) + tail
        }

        let range = NSRange(text.startIndex..., in: text)
        for item in compiled {
            guard let match = item.regex.firstMatch(in: text, options: [], range: range) else { continue }
            return fill(item.ar, match: match, in: text, depth: depth)
        }

        // "5 questions · Public": every piece on its own.
        if text.contains(" · ") {
            return text.components(separatedBy: " · ")
                .map { translate($0, depth: depth + 1) }
                .joined(separator: " · ")
        }

        // Several sentences: every sentence on its own.
        let sentences = splitSentences(text)
        if sentences.count > 1 {
            return sentences.map { translate($0, depth: depth + 1) }.joined(separator: " ")
        }

        // Same words, different capital letters ("Outdated information" / "Outdated Information").
        if let match = lowerCased[text.lowercased()] { return match }

        // A sentence that only differs by its last full stop.
        if text.hasSuffix(".") {
            let base = String(text.dropLast())
            let translated = translate(base, depth: depth + 1)
            if translated != base { return translated + "." }
        }
        return text
    }

    private static func splitSentences(_ text: String) -> [String] {
        var result: [String] = []
        var current = ""
        let chars = Array(text)
        for (i, ch) in chars.enumerated() {
            current.append(ch)
            if ".!?".contains(ch), i + 1 < chars.count, chars[i + 1] == " " {
                result.append(current)
                current = ""
            }
        }
        if !current.isEmpty { result.append(current.trimmingCharacters(in: .whitespaces)) }
        return result.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    private static func fill(_ template: String, match: NSTextCheckingResult, in text: String, depth: Int) -> String {
        var output = template
        guard let tag = try? NSRegularExpression(pattern: "\\{(\\d)(:t)?\\}") else { return template }
        let found = tag.matches(in: template, range: NSRange(template.startIndex..., in: template)).reversed()
        for m in found {
            guard let whole = Range(m.range, in: output),
                  let numberRange = Range(m.range(at: 1), in: template),
                  let index = Int(template[numberRange]),
                  index < match.numberOfRanges,
                  let partRange = Range(match.range(at: index), in: text) else { continue }
            var part = String(text[partRange])
            if m.range(at: 2).location != NSNotFound { part = translate(part, depth: depth + 1) }
            output.replaceSubrange(whole, with: part)
        }
        return output
    }
}
