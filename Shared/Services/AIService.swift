import SwiftUI
import Combine
#if os(macOS)
import AppKit
#else
import UIKit
#endif

#if canImport(FoundationModels)
import FoundationModels
#endif

// MARK: - AI Availability

enum AIAvailability: Equatable {
    case available
    case unavailable(reason: String)

    var isAvailable: Bool {
        if case .available = self { return true }
        return false
    }

    var statusMessage: String {
        switch self {
        case .available:
            return "On-device AI ready"
        case .unavailable(let reason):
            return reason
        }
    }

    var statusIcon: String {
        switch self {
        case .available:
            return "checkmark.circle.fill"
        case .unavailable:
            return "xmark.circle.fill"
        }
    }
}

@MainActor
class AIService: ObservableObject {
    @Published var suggestions: [AISuggestion] = []
    @Published var inlineCorrections: [InlineCorrection] = []
    @Published var isAnalyzing: Bool = false
    @Published private(set) var availability: AIAvailability = .unavailable(reason: "Checking...")

    private var analysisTask: Task<Void, Never>?
    private var sentenceCheckTask: Task<Void, Never>?
    private let debounceInterval: TimeInterval = 0.3 // Faster for inline corrections
    private var lastCheckedSentences: Set<String> = []
    private var previousText: String = ""

    // Common typos with high confidence (auto-correct)
    private let highConfidenceTypos: [String: String] = [
        "teh": "the",
        "hte": "the",
        "taht": "that",
        "thta": "that",
        "adn": "and",
        "nad": "and",
        "fro": "for",
        "fo": "of",
        "ot": "to",
        "ti": "it",
        "si": "is",
        "ont": "not",
        "nto": "not",
        "jsut": "just",
        "juts": "just",
        "liek": "like",
        "knwo": "know",
        "konw": "know",
        "wnat": "want",
        "watn": "want",
        "wnt": "want",
        "wan": "want",
        "wiht": "with",
        "wtih": "with",
        "form": "from",
        "ahve": "have",
        "hvae": "have",
        "cna": "can",
        "yuo": "you",
        "youre": "you're",
        "dont": "don't",
        "didnt": "didn't",
        "wont": "won't",
        "cant": "can't",
        "isnt": "isn't",
        "wasnt": "wasn't",
        "wouldnt": "wouldn't",
        "couldnt": "couldn't",
        "shouldnt": "shouldn't",
        "havent": "haven't",
        "hasnt": "hasn't",
        "hadnt": "hadn't",
        "thier": "their",
        "recieve": "receive",
        "beleive": "believe",
        "occured": "occurred",
        "seperate": "separate",
        "definately": "definitely",
        "accomodate": "accommodate",
        "occurence": "occurrence",
        "untill": "until",
        "begining": "beginning",
        "comming": "coming",
        "goverment": "government",
        "enviroment": "environment",
        "independant": "independent",
        "neccessary": "necessary",
        "occassion": "occasion",
        "priviledge": "privilege",
        "pronounciation": "pronunciation",
        "publically": "publicly",
        "recomend": "recommend",
        "refered": "referred",
        "relevent": "relevant",
        "repeatition": "repetition",
        "succesful": "successful",
        "suprise": "surprise",
        "tommorow": "tomorrow",
        "truely": "truly",
        "wierd": "weird",
        "writting": "writing",
        "alot": "a lot",
    ]

    // Lower confidence corrections (show suggestion)
    private let lowConfidenceTypos: [String: String] = [
        "there": "their", // Context dependent
        "your": "you're", // Context dependent
        "its": "it's", // Context dependent
        "affect": "effect", // Context dependent
        "then": "than", // Context dependent
        "loose": "lose", // Common confusion
        "accept": "except", // Context dependent
        "whose": "who's", // Context dependent
    ]

    init() {
        checkAvailability()
    }

    // MARK: - Availability Check

    func checkAvailability() {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, iOS 26.0, *) {
            Task {
                await updateAvailability()
            }
        } else {
            availability = .unavailable(reason: "Requires macOS 26+ or iOS 26+")
        }
        #else
        availability = .unavailable(reason: "Requires macOS 26+ or iOS 26+")
        #endif
    }

    #if canImport(FoundationModels)
    @available(macOS 26.0, iOS 26.0, *)
    private func updateAvailability() async {
        let model = SystemLanguageModel.default
        switch model.availability {
        case .available:
            availability = .available
        case .unavailable(let reason):
            let message = String(describing: reason)
            if message.contains("deviceNotSupported") || message.contains("Device") {
                availability = .unavailable(reason: "Device not supported (requires Apple Silicon)")
            } else if message.contains("appleIntelligence") || message.contains("Intelligence") {
                availability = .unavailable(reason: "Enable Apple Intelligence in Settings")
            } else if message.contains("modelNotReady") || message.contains("Ready") {
                availability = .unavailable(reason: "AI model not ready, try again later")
            } else {
                availability = .unavailable(reason: "AI unavailable")
            }
        @unknown default:
            availability = .unavailable(reason: "AI unavailable")
        }
    }
    #endif

    // MARK: - Text Analysis

    func analyzeText(_ text: String) {
        analysisTask?.cancel()

        guard !text.isEmpty else {
            suggestions = []
            inlineCorrections = []
            previousText = ""
            return
        }

        // Check if a sentence was just completed
        let justCompletedSentence = detectCompletedSentence(previousText: previousText, newText: text)
        previousText = text

        analysisTask = Task {
            try? await Task.sleep(for: .seconds(debounceInterval))

            guard !Task.isCancelled else { return }

            isAnalyzing = true
            defer { isAnalyzing = false }

            // Always do fast local analysis for inline corrections
            let corrections = findInlineCorrections(in: text)
            guard !Task.isCancelled else { return }
            inlineCorrections = corrections

            #if canImport(FoundationModels)
            if #available(macOS 26.0, iOS 26.0, *), availability.isAvailable {
                let newSuggestions = await analyzeWithFoundationModels(text)
                guard !Task.isCancelled else { return }
                suggestions = newSuggestions
                return
            }
            #endif

            // Fallback - convert corrections to suggestions for legacy UI
            let newSuggestions = await performLocalAnalysis(text)
            guard !Task.isCancelled else { return }
            suggestions = newSuggestions
        }

        // If a sentence was just completed, run grammar check on it
        if let sentence = justCompletedSentence {
            checkSentenceGrammar(sentence: sentence, in: text)
        }
    }

    // MARK: - Sentence Completion Detection

    private func detectCompletedSentence(previousText: String, newText: String) -> String? {
        // Check if new text ends with sentence-ending punctuation or newline
        let sentenceEnders: [Character] = [".", "!", "?"]

        // Find where the texts differ
        guard newText.count > previousText.count else { return nil }

        let newChars = newText.suffix(newText.count - previousText.count)

        // Check if user just typed a sentence-ending character or newline
        guard let lastNewChar = newChars.last else { return nil }

        let isNewline = lastNewChar == "\n" || lastNewChar == "\r"
        let isSentenceEnd = sentenceEnders.contains(lastNewChar)

        guard isNewline || isSentenceEnd else { return nil }

        // For newlines, extract the line that was just completed
        if isNewline {
            return extractLastLine(from: previousText)
        }

        // For sentence endings, extract the last completed sentence
        return extractLastSentence(from: newText)
    }

    private func extractLastLine(from text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // Get the last line
        let lines = trimmed.components(separatedBy: .newlines)
        guard let lastLine = lines.last else { return nil }

        let line = lastLine.trimmingCharacters(in: .whitespacesAndNewlines)

        // Skip very short lines or already checked ones
        guard line.count >= 10 else { return nil }

        let normalized = line.lowercased()
        if lastCheckedSentences.contains(normalized) {
            return nil
        }

        // Keep set from growing too large
        if lastCheckedSentences.count > 50 {
            lastCheckedSentences.removeAll()
        }
        lastCheckedSentences.insert(normalized)

        return line
    }

    private func extractLastSentence(from text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // Find the last sentence (ends with . ! ?)
        let sentencePattern = "[^.!?]*[.!?]"
        guard let regex = try? NSRegularExpression(pattern: sentencePattern, options: []) else {
            return nil
        }

        let nsText = trimmed as NSString
        let matches = regex.matches(in: trimmed, options: [], range: NSRange(location: 0, length: nsText.length))

        guard let lastMatch = matches.last else { return nil }

        let sentence = nsText.substring(with: lastMatch.range).trimmingCharacters(in: .whitespacesAndNewlines)

        // Skip very short sentences or already checked ones
        guard sentence.count >= 10 else { return nil }

        let normalized = sentence.lowercased()
        if lastCheckedSentences.contains(normalized) {
            return nil
        }

        // Keep set from growing too large
        if lastCheckedSentences.count > 50 {
            lastCheckedSentences.removeAll()
        }
        lastCheckedSentences.insert(normalized)

        return sentence
    }

    // MARK: - Sentence Grammar Check

    private func checkSentenceGrammar(sentence: String, in fullText: String) {
        sentenceCheckTask?.cancel()

        sentenceCheckTask = Task {
            // Small delay to avoid interfering with typing
            try? await Task.sleep(for: .milliseconds(100))
            guard !Task.isCancelled else { return }

            let corrections = await proofreadSentence(sentence, in: fullText)
            guard !Task.isCancelled else { return }

            // Merge with existing corrections
            if !corrections.isEmpty {
                var currentCorrections = inlineCorrections

                for correction in corrections {
                    // Avoid duplicates
                    let isDuplicate = currentCorrections.contains { existing in
                        existing.range.location == correction.range.location &&
                        existing.replacement == correction.replacement
                    }
                    if !isDuplicate {
                        currentCorrections.append(correction)
                    }
                }

                inlineCorrections = currentCorrections
            }
        }
    }

    private func proofreadSentence(_ sentence: String, in fullText: String) async -> [InlineCorrection] {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, iOS 26.0, *), availability.isAvailable {
            return await proofreadWithFoundationModels(sentence: sentence, in: fullText)
        }
        #endif

        // Local grammar checks fallback
        return proofreadLocally(sentence: sentence, in: fullText)
    }

    #if canImport(FoundationModels)
    @available(macOS 26.0, iOS 26.0, *)
    private func proofreadWithFoundationModels(sentence: String, in fullText: String) async -> [InlineCorrection] {
        let prompt = """
        Proofread this sentence and fix any grammar errors. Return ONLY the corrected sentence, nothing else. If no corrections needed, return the original sentence exactly.

        Sentence: \(sentence)
        """

        do {
            let session = LanguageModelSession()
            let response = try await session.respond(to: prompt)
            let corrected = response.content.trimmingCharacters(in: .whitespacesAndNewlines)

            // If corrected is different, create a correction
            if corrected != sentence && !corrected.isEmpty {
                // Find the sentence in the full text
                if let range = fullText.range(of: sentence) {
                    let nsRange = NSRange(range, in: fullText)
                    return [InlineCorrection(
                        range: nsRange,
                        original: sentence,
                        replacement: corrected,
                        confidence: 0.85 // Show as suggestion, not auto-correct
                    )]
                }
            }
        } catch {
            print("Sentence proofreading error: \(error)")
        }

        return []
    }
    #endif

    private func proofreadLocally(sentence: String, in fullText: String) -> [InlineCorrection] {
        var corrections: [InlineCorrection] = []

        // Find sentence location in full text
        guard let sentenceRange = fullText.range(of: sentence) else {
            return corrections
        }
        let sentenceNSRange = NSRange(sentenceRange, in: fullText)

        // Local grammar patterns to check

        // Pattern 1: "a" before vowel sound → "an"
        let aVowelPattern = "\\ba\\s+([aeiouAEIOU]\\w+)"
        if let regex = try? NSRegularExpression(pattern: aVowelPattern, options: []) {
            let matches = regex.matches(in: sentence, options: [], range: NSRange(location: 0, length: sentence.utf16.count))
            for match in matches {
                let fullMatchRange = match.range
                let wordRange = match.range(at: 1)
                let word = (sentence as NSString).substring(with: wordRange)

                // Calculate position in full text
                let adjustedRange = NSRange(
                    location: sentenceNSRange.location + fullMatchRange.location,
                    length: fullMatchRange.length
                )

                corrections.append(InlineCorrection(
                    range: adjustedRange,
                    original: (sentence as NSString).substring(with: fullMatchRange),
                    replacement: "an \(word)",
                    confidence: 0.9
                ))
            }
        }

        // Pattern 2: "an" before consonant sound → "a"
        let anConsonantPattern = "\\ban\\s+([bcdfghjklmnpqrstvwxyzBCDFGHJKLMNPQRSTVWXYZ]\\w+)"
        if let regex = try? NSRegularExpression(pattern: anConsonantPattern, options: []) {
            let matches = regex.matches(in: sentence, options: [], range: NSRange(location: 0, length: sentence.utf16.count))
            for match in matches {
                let fullMatchRange = match.range
                let wordRange = match.range(at: 1)
                let word = (sentence as NSString).substring(with: wordRange)

                // Skip words that sound like they start with vowel (e.g., "hour", "honest")
                let silentHWords = ["hour", "honest", "honor", "honour", "heir"]
                if silentHWords.contains(word.lowercased()) {
                    continue
                }

                let adjustedRange = NSRange(
                    location: sentenceNSRange.location + fullMatchRange.location,
                    length: fullMatchRange.length
                )

                corrections.append(InlineCorrection(
                    range: adjustedRange,
                    original: (sentence as NSString).substring(with: fullMatchRange),
                    replacement: "a \(word)",
                    confidence: 0.9
                ))
            }
        }

        // Pattern 3: Double "the the", "a a", etc.
        let doubleArticlePattern = "\\b(the|a|an)\\s+\\1\\b"
        if let regex = try? NSRegularExpression(pattern: doubleArticlePattern, options: [.caseInsensitive]) {
            let matches = regex.matches(in: sentence, options: [], range: NSRange(location: 0, length: sentence.utf16.count))
            for match in matches {
                let articleRange = match.range(at: 1)
                let article = (sentence as NSString).substring(with: articleRange)

                let adjustedRange = NSRange(
                    location: sentenceNSRange.location + match.range.location,
                    length: match.range.length
                )

                corrections.append(InlineCorrection(
                    range: adjustedRange,
                    original: (sentence as NSString).substring(with: match.range),
                    replacement: article,
                    confidence: 1.0
                ))
            }
        }

        // Pattern 4: Subject-verb agreement: "I is", "you is", "they is", "we is"
        let subjectVerbPattern = "\\b(I|you|they|we)\\s+is\\b"
        if let regex = try? NSRegularExpression(pattern: subjectVerbPattern, options: [.caseInsensitive]) {
            let matches = regex.matches(in: sentence, options: [], range: NSRange(location: 0, length: sentence.utf16.count))
            for match in matches {
                let subjectRange = match.range(at: 1)
                let subject = (sentence as NSString).substring(with: subjectRange)
                let verb = subject.lowercased() == "i" ? "am" : "are"

                let adjustedRange = NSRange(
                    location: sentenceNSRange.location + match.range.location,
                    length: match.range.length
                )

                corrections.append(InlineCorrection(
                    range: adjustedRange,
                    original: (sentence as NSString).substring(with: match.range),
                    replacement: "\(subject) \(verb)",
                    confidence: 1.0
                ))
            }
        }

        // Pattern 5: "he/she/it are" → "he/she/it is"
        let heArePattern = "\\b(he|she|it)\\s+are\\b"
        if let regex = try? NSRegularExpression(pattern: heArePattern, options: [.caseInsensitive]) {
            let matches = regex.matches(in: sentence, options: [], range: NSRange(location: 0, length: sentence.utf16.count))
            for match in matches {
                let subjectRange = match.range(at: 1)
                let subject = (sentence as NSString).substring(with: subjectRange)

                let adjustedRange = NSRange(
                    location: sentenceNSRange.location + match.range.location,
                    length: match.range.length
                )

                corrections.append(InlineCorrection(
                    range: adjustedRange,
                    original: (sentence as NSString).substring(with: match.range),
                    replacement: "\(subject) is",
                    confidence: 1.0
                ))
            }
        }

        // Pattern 6: Missing comma before "but", "and", "or" in compound sentences
        // This is trickier and might have false positives, so lower confidence

        return corrections
    }

    // MARK: - Inline Corrections

    private func findInlineCorrections(in text: String) -> [InlineCorrection] {
        var corrections: [InlineCorrection] = []

        // First, check punctuation issues
        corrections.append(contentsOf: findPunctuationCorrections(in: text))

        // Then check spelling
        let words = extractWords(from: text)

        for (word, range) in words {
            let lowercased = word.lowercased()

            // Skip very short words (1-2 chars) unless in our known list
            if word.count <= 2 && highConfidenceTypos[lowercased] == nil {
                continue
            }

            // Check high confidence typos (auto-correct)
            if let replacement = highConfidenceTypos[lowercased] {
                let correctedReplacement = preserveCapitalization(original: word, replacement: replacement)
                corrections.append(InlineCorrection(
                    range: range,
                    original: word,
                    replacement: correctedReplacement,
                    confidence: 1.0
                ))
            }
            // Check low confidence typos (suggest only)
            else if let replacement = lowConfidenceTypos[lowercased] {
                let correctedReplacement = preserveCapitalization(original: word, replacement: replacement)
                corrections.append(InlineCorrection(
                    range: range,
                    original: word,
                    replacement: correctedReplacement,
                    confidence: 0.6
                ))
            }
            // Use system spell checker for unknown words
            else if let correction = checkSpelling(word: word, range: range) {
                corrections.append(correction)
            }
        }

        return corrections
    }

    // MARK: - Punctuation Corrections

    private func findPunctuationCorrections(in text: String) -> [InlineCorrection] {
        var corrections: [InlineCorrection] = []
        let nsText = text as NSString

        // Pattern 1: Missing space after punctuation (but not in numbers like 3.14 or URLs)
        // Match: punctuation followed by letter (not space, not digit)
        let missingSpacePattern = "([.!?,:;])([A-Za-z])"
        if let regex = try? NSRegularExpression(pattern: missingSpacePattern, options: []) {
            let matches = regex.matches(in: text, options: [], range: NSRange(location: 0, length: nsText.length))
            for match in matches.reversed() { // Reverse to not invalidate ranges
                let fullRange = match.range
                let punctuation = nsText.substring(with: match.range(at: 1))
                let letter = nsText.substring(with: match.range(at: 2))

                // Capitalize if after sentence-ending punctuation
                let newLetter = ".!?".contains(punctuation) ? letter.uppercased() : letter

                corrections.append(InlineCorrection(
                    range: fullRange,
                    original: nsText.substring(with: fullRange),
                    replacement: "\(punctuation) \(newLetter)",
                    confidence: 1.0
                ))
            }
        }

        // Pattern 2: Double spaces → single space
        let doubleSpacePattern = "  +"
        if let regex = try? NSRegularExpression(pattern: doubleSpacePattern, options: []) {
            let matches = regex.matches(in: text, options: [], range: NSRange(location: 0, length: nsText.length))
            for match in matches.reversed() {
                corrections.append(InlineCorrection(
                    range: match.range,
                    original: nsText.substring(with: match.range),
                    replacement: " ",
                    confidence: 1.0
                ))
            }
        }

        // Pattern 3: Space before punctuation (e.g., "Hello ," → "Hello,")
        let spaceBeforePunctPattern = " ([.!?,:;])"
        if let regex = try? NSRegularExpression(pattern: spaceBeforePunctPattern, options: []) {
            let matches = regex.matches(in: text, options: [], range: NSRange(location: 0, length: nsText.length))
            for match in matches.reversed() {
                let punctuation = nsText.substring(with: match.range(at: 1))
                corrections.append(InlineCorrection(
                    range: match.range,
                    original: nsText.substring(with: match.range),
                    replacement: punctuation,
                    confidence: 1.0
                ))
            }
        }

        // Pattern 4: Lowercase after sentence-ending punctuation
        let lowercaseAfterSentencePattern = "([.!?])\\s+([a-z])"
        if let regex = try? NSRegularExpression(pattern: lowercaseAfterSentencePattern, options: []) {
            let matches = regex.matches(in: text, options: [], range: NSRange(location: 0, length: nsText.length))
            for match in matches.reversed() {
                let fullMatch = nsText.substring(with: match.range)
                let punctuation = nsText.substring(with: match.range(at: 1))
                let letter = nsText.substring(with: match.range(at: 2))

                // Get the whitespace between punctuation and letter
                let punctEnd = match.range(at: 1).location + match.range(at: 1).length
                let letterStart = match.range(at: 2).location
                let whitespace = nsText.substring(with: NSRange(location: punctEnd, length: letterStart - punctEnd))

                corrections.append(InlineCorrection(
                    range: match.range,
                    original: fullMatch,
                    replacement: "\(punctuation)\(whitespace)\(letter.uppercased())",
                    confidence: 1.0
                ))
            }
        }

        // Pattern 5: "i" → "I" when standalone word
        let lowercaseIPattern = "\\bi\\b"
        if let regex = try? NSRegularExpression(pattern: lowercaseIPattern, options: []) {
            let matches = regex.matches(in: text, options: [], range: NSRange(location: 0, length: nsText.length))
            for match in matches.reversed() {
                corrections.append(InlineCorrection(
                    range: match.range,
                    original: "i",
                    replacement: "I",
                    confidence: 1.0
                ))
            }
        }

        return corrections
    }

    #if os(macOS)
    private func checkSpelling(word: String, range: NSRange) -> InlineCorrection? {
        let checker = NSSpellChecker.shared
        let wordRange = NSRange(location: 0, length: word.utf16.count)
        let misspelledRange = checker.checkSpelling(of: word, startingAt: 0)

        // Word is misspelled
        if misspelledRange.location != NSNotFound {
            // Get correction suggestions
            let guesses = checker.guesses(forWordRange: wordRange, in: word, language: nil, inSpellDocumentWithTag: 0) ?? []

            if let firstGuess = guesses.first {
                // Calculate confidence based on edit distance
                let confidence = calculateConfidence(original: word, suggestion: firstGuess)
                let correctedReplacement = preserveCapitalization(original: word, replacement: firstGuess)

                return InlineCorrection(
                    range: range,
                    original: word,
                    replacement: correctedReplacement,
                    confidence: confidence
                )
            }
        }
        return nil
    }

    private func calculateConfidence(original: String, suggestion: String) -> Double {
        let originalLower = original.lowercased()
        let suggestionLower = suggestion.lowercased()

        // Same word (case difference only) - don't correct
        if originalLower == suggestionLower {
            return 0.0
        }

        let distance = levenshteinDistance(originalLower, suggestionLower)
        let maxLen = max(original.count, suggestion.count)

        // Single character difference = high confidence auto-correct
        if distance == 1 {
            return 0.98
        }
        // Two character difference = medium-high confidence
        else if distance == 2 && maxLen >= 5 {
            return 0.90
        }
        // More differences = lower confidence, show as suggestion
        else {
            let similarity = 1.0 - (Double(distance) / Double(maxLen))
            return min(0.7, similarity)
        }
    }

    private func levenshteinDistance(_ s1: String, _ s2: String) -> Int {
        let s1Array = Array(s1)
        let s2Array = Array(s2)
        let m = s1Array.count
        let n = s2Array.count

        if m == 0 { return n }
        if n == 0 { return m }

        var matrix = [[Int]](repeating: [Int](repeating: 0, count: n + 1), count: m + 1)

        for i in 0...m { matrix[i][0] = i }
        for j in 0...n { matrix[0][j] = j }

        for i in 1...m {
            for j in 1...n {
                let cost = s1Array[i-1] == s2Array[j-1] ? 0 : 1
                matrix[i][j] = min(
                    matrix[i-1][j] + 1,      // deletion
                    matrix[i][j-1] + 1,      // insertion
                    matrix[i-1][j-1] + cost  // substitution
                )
            }
        }

        return matrix[m][n]
    }
    #else
    private func checkSpelling(word: String, range: NSRange) -> InlineCorrection? {
        // iOS: Use UITextChecker
        let checker = UITextChecker()
        let wordRange = NSRange(location: 0, length: word.utf16.count)
        let misspelledRange = checker.rangeOfMisspelledWord(
            in: word,
            range: wordRange,
            startingAt: 0,
            wrap: false,
            language: "en"
        )

        if misspelledRange.location != NSNotFound {
            let guesses = checker.guesses(forWordRange: wordRange, in: word, language: "en") ?? []
            if let firstGuess = guesses.first {
                let correctedReplacement = preserveCapitalization(original: word, replacement: firstGuess)
                return InlineCorrection(
                    range: range,
                    original: word,
                    replacement: correctedReplacement,
                    confidence: 0.7 // Medium confidence for system suggestions
                )
            }
        }
        return nil
    }
    #endif

    private func extractWords(from text: String) -> [(String, NSRange)] {
        var results: [(String, NSRange)] = []
        let nsText = text as NSString

        // Use word boundary regex
        let pattern = "\\b[a-zA-Z']+\\b"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else {
            return results
        }

        let matches = regex.matches(in: text, options: [], range: NSRange(location: 0, length: nsText.length))

        for match in matches {
            let word = nsText.substring(with: match.range)
            results.append((word, match.range))
        }

        return results
    }

    private func preserveCapitalization(original: String, replacement: String) -> String {
        guard !original.isEmpty, !replacement.isEmpty else { return replacement }

        // Check if original is all caps
        if original == original.uppercased() && original != original.lowercased() {
            return replacement.uppercased()
        }

        // Check if original starts with capital
        if original.first?.isUppercase == true {
            return replacement.prefix(1).uppercased() + replacement.dropFirst()
        }

        return replacement
    }

    func markCorrectionApplied(_ correction: InlineCorrection) {
        inlineCorrections.removeAll { $0.id == correction.id }
    }

    func dismissSuggestion(_ suggestion: AISuggestion) {
        suggestions.removeAll { $0.id == suggestion.id }
    }

    func clearSuggestions() {
        suggestions = []
        inlineCorrections = []
    }

    // MARK: - Selection Actions

    enum RewriteStyle: String, CaseIterable {
        case proofread = "Proofread"
        case rewrite = "Rewrite"
        case shorter = "Make Shorter"
        case longer = "Make Longer"
        case formal = "More Formal"
        case casual = "More Casual"
        case simpler = "Simplify"
    }

    func rewriteSelection(_ text: String, style: RewriteStyle) async -> String? {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }

        #if canImport(FoundationModels)
        if #available(macOS 26.0, iOS 26.0, *), availability.isAvailable {
            return await rewriteWithFoundationModels(text: text, style: style)
        }
        #endif

        // Local fallback for basic proofreading
        if style == .proofread {
            return rewriteLocally(text: text, style: style)
        }

        return nil
    }

    #if canImport(FoundationModels)
    @available(macOS 26.0, iOS 26.0, *)
    private func rewriteWithFoundationModels(text: String, style: RewriteStyle) async -> String? {
        let prompt: String

        switch style {
        case .proofread:
            prompt = """
            Proofread and fix any grammar, spelling, or punctuation errors in this text. Keep the meaning and style the same. Return ONLY the corrected text, nothing else.

            Text: \(text)
            """
        case .rewrite:
            prompt = """
            Rewrite this text to improve clarity and flow while keeping the same meaning. Return ONLY the rewritten text, nothing else.

            Text: \(text)
            """
        case .shorter:
            prompt = """
            Make this text more concise while keeping the key meaning. Remove unnecessary words. Return ONLY the shortened text, nothing else.

            Text: \(text)
            """
        case .longer:
            prompt = """
            Expand this text with more detail and explanation while keeping the same meaning. Return ONLY the expanded text, nothing else.

            Text: \(text)
            """
        case .formal:
            prompt = """
            Rewrite this text in a more formal, professional tone. Return ONLY the rewritten text, nothing else.

            Text: \(text)
            """
        case .casual:
            prompt = """
            Rewrite this text in a more casual, conversational tone. Return ONLY the rewritten text, nothing else.

            Text: \(text)
            """
        case .simpler:
            prompt = """
            Simplify this text using shorter words and simpler sentence structures. Make it easier to read. Return ONLY the simplified text, nothing else.

            Text: \(text)
            """
        }

        do {
            let session = LanguageModelSession()
            let response = try await session.respond(to: prompt)
            let result = response.content.trimmingCharacters(in: .whitespacesAndNewlines)
            return result.isEmpty ? nil : result
        } catch {
            print("Rewrite error: \(error)")
            return nil
        }
    }
    #endif

    private func rewriteLocally(text: String, style: RewriteStyle) -> String? {
        guard style == .proofread else { return nil }

        var result = text

        // Apply basic corrections
        // Fix common contractions
        let contractions = [
            "dont": "don't",
            "didnt": "didn't",
            "wont": "won't",
            "cant": "can't",
            "isnt": "isn't",
            "wasnt": "wasn't",
            "arent": "aren't",
            "werent": "weren't",
            "hasnt": "hasn't",
            "havent": "haven't",
            "hadnt": "hadn't",
            "wouldnt": "wouldn't",
            "couldnt": "couldn't",
            "shouldnt": "shouldn't",
            "youre": "you're",
            "theyre": "they're",
            "were": "we're",
            "ive": "I've",
            "youve": "you've",
            "weve": "we've",
            "theyve": "they've",
            "ill": "I'll",
            "youll": "you'll",
            "well": "we'll",
            "theyll": "they'll",
            "im": "I'm"
        ]

        for (wrong, correct) in contractions {
            let pattern = "\\b\(wrong)\\b"
            if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) {
                result = regex.stringByReplacingMatches(
                    in: result,
                    options: [],
                    range: NSRange(location: 0, length: result.utf16.count),
                    withTemplate: correct
                )
            }
        }

        // Fix "i" → "I"
        if let regex = try? NSRegularExpression(pattern: "\\bi\\b", options: []) {
            result = regex.stringByReplacingMatches(
                in: result,
                options: [],
                range: NSRange(location: 0, length: result.utf16.count),
                withTemplate: "I"
            )
        }

        // Fix double spaces
        while result.contains("  ") {
            result = result.replacingOccurrences(of: "  ", with: " ")
        }

        return result == text ? nil : result
    }

    // MARK: - Title Generation

    func generateTitle(from content: String) async -> String? {
        let trimmedContent = content.trimmingCharacters(in: .whitespacesAndNewlines)

        // Need at least 20 characters to generate a meaningful title
        guard trimmedContent.count >= 20 else { return nil }

        #if canImport(FoundationModels)
        if #available(macOS 26.0, iOS 26.0, *), availability.isAvailable {
            return await generateTitleWithFoundationModels(content: trimmedContent)
        }
        #endif

        // Fallback: Extract title locally
        return generateTitleLocally(from: trimmedContent)
    }

    #if canImport(FoundationModels)
    @available(macOS 26.0, iOS 26.0, *)
    private func generateTitleWithFoundationModels(content: String) async -> String? {
        // Only use first 500 chars for title generation
        let truncated = String(content.prefix(500))

        let prompt = """
        Generate a short, concise title (3-7 words) for this text. Return ONLY the title, nothing else.

        Text:
        \(truncated)
        """

        do {
            let session = LanguageModelSession()
            let response = try await session.respond(to: prompt)
            let title = response.content.trimmingCharacters(in: .whitespacesAndNewlines)
            // Remove quotes if the model added them
            return title.trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
        } catch {
            print("Title generation error: \(error)")
            return generateTitleLocally(from: content)
        }
    }
    #endif

    private func generateTitleLocally(from content: String) -> String? {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // Get first line
        let firstLine = trimmed.components(separatedBy: .newlines).first ?? trimmed

        // Strategy 1: Use first sentence if it's short enough
        let sentenceEnders = CharacterSet(charactersIn: ".!?")
        if let endIndex = firstLine.unicodeScalars.firstIndex(where: { sentenceEnders.contains($0) }) {
            let firstSentence = String(firstLine[..<endIndex]).trimmingCharacters(in: .whitespacesAndNewlines)
            if firstSentence.count >= 5 && firstSentence.count <= 60 {
                return firstSentence
            }
        }

        // Strategy 2: Use first N words (up to 50 chars)
        let words = firstLine.split(whereSeparator: { $0.isWhitespace })
        var title = ""
        for word in words.prefix(8) {
            let newTitle = title.isEmpty ? String(word) : title + " " + String(word)
            if newTitle.count > 50 {
                break
            }
            title = newTitle
        }

        if title.count >= 5 {
            // Clean up trailing punctuation and add ellipsis if truncated
            title = title.trimmingCharacters(in: .punctuationCharacters)
            if title.count < trimmed.count {
                title += "..."
            }
            return title
        }

        return nil
    }

    // MARK: - Foundation Models Analysis

    #if canImport(FoundationModels)
    @available(macOS 26.0, iOS 26.0, *)
    private func analyzeWithFoundationModels(_ text: String) async -> [AISuggestion] {
        let prompt = """
        Analyze this text for writing improvements. Identify up to 5 issues in these categories:
        - Grammar errors
        - Spelling mistakes
        - Clarity improvements
        - Style suggestions
        - Word choice improvements

        For each issue, respond in this exact format (one per line):
        CATEGORY|ORIGINAL_TEXT|SUGGESTION|DESCRIPTION

        Categories must be one of: grammar, spelling, clarity, style, wordChoice

        Text to analyze:
        \(text)

        If no issues found, respond with: NONE
        """

        do {
            let session = LanguageModelSession()
            let response = try await session.respond(to: prompt)
            return parseFoundationModelsResponse(response.content, originalText: text)
        } catch {
            print("Foundation Models error: \(error)")
            return await performLocalAnalysis(text)
        }
    }

    @available(macOS 26.0, iOS 26.0, *)
    private func parseFoundationModelsResponse(_ response: String, originalText: String) -> [AISuggestion] {
        var results: [AISuggestion] = []

        let lines = response.components(separatedBy: .newlines)
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed == "NONE" { continue }

            let parts = trimmed.components(separatedBy: "|")
            guard parts.count >= 4 else { continue }

            let categoryString = parts[0].lowercased().trimmingCharacters(in: .whitespaces)
            let original = parts[1].trimmingCharacters(in: .whitespaces)
            let suggestion = parts[2].trimmingCharacters(in: .whitespaces)
            let description = parts[3].trimmingCharacters(in: .whitespaces)

            let category: SuggestionCategory
            switch categoryString {
            case "grammar":
                category = .grammar
            case "spelling":
                category = .spelling
            case "clarity":
                category = .clarity
            case "style":
                category = .style
            case "wordchoice":
                category = .wordChoice
            default:
                category = .style
            }

            if let range = originalText.range(of: original) {
                let nsRange = NSRange(range, in: originalText)
                results.append(AISuggestion(
                    type: .replacement(range: nsRange, newText: suggestion),
                    category: category,
                    description: description,
                    originalText: original
                ))
            } else {
                results.append(AISuggestion(
                    type: .style(message: suggestion),
                    category: category,
                    description: description,
                    originalText: original
                ))
            }
        }

        return Array(results.prefix(5))
    }
    #endif

    // MARK: - Local Analysis Fallback

    private func performLocalAnalysis(_ text: String) async -> [AISuggestion] {
        var results: [AISuggestion] = []

        // Check for passive voice patterns
        if text.contains(" was ") || text.contains(" were ") {
            if let range = text.range(of: " was ") {
                results.append(AISuggestion(
                    type: .style(message: "Consider using active voice"),
                    category: .style,
                    description: "This sentence may use passive voice. Consider rewriting for more direct expression.",
                    originalText: String(text[range])
                ))
            }
        }

        // Check for very long sentences
        let sentences = text.components(separatedBy: CharacterSet(charactersIn: ".!?"))
        for sentence in sentences {
            let wordCount = sentence.split(separator: " ").count
            if wordCount > 35 {
                results.append(AISuggestion(
                    type: .style(message: "Long sentence detected"),
                    category: .clarity,
                    description: "This sentence has \(wordCount) words. Consider breaking it into shorter sentences for clarity.",
                    originalText: String(sentence.prefix(50)) + "..."
                ))
            }
        }

        return Array(results.prefix(5))
    }
}
