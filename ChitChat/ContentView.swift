//
//  ContentView.swift
//  ChitChat
//
//  Created by Yogesh Sharma on 2/26/26.
//

import SwiftUI
import Combine
import AVFoundation
import FoundationModels
import SwiftData

// MARK: - Models
enum WritingStage: Int, CaseIterable, Identifiable {
    case simpleSentence
    case compoundSentence
    case complexSentence
    case paragraph
    case essay

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .simpleSentence: return "Level 1: Simple Sentence"
        case .compoundSentence: return "Level 2: Compound Sentence"
        case .complexSentence: return "Level 3: Complex Sentence"
        case .paragraph: return "Level 4: Paragraph"
        case .essay: return "Level 5: Essay"
        }
    }

    var prompt: String {
        switch self {
        case .simpleSentence:
            return "Write one simple sentence about your favorite animal."
        case .compoundSentence:
            return "Write a sentence with two ideas joined by a conjunction (and, but, or)."
        case .complexSentence:
            return "Write a complex sentence that uses because, although, or when."
        case .paragraph:
            return "Write a short paragraph (3-5 sentences) describing a fun day."
        case .essay:
            return "Write a short essay (5+ sentences) about a hero you admire. Include an introduction, details, and a conclusion."
        }
    }

    var targetHints: [String] {
        switch self {
        case .simpleSentence:
            return ["Start with a capital letter.", "End with a period.", "Use a describing word (adjective)."]
        case .compoundSentence:
            return ["Use a conjunction like 'and', 'but', or 'or'.", "Make sure both parts can stand alone."]
        case .complexSentence:
            return ["Use 'because', 'although', or 'when'.", "Check your comma placement."]
        case .paragraph:
            return ["3-5 sentences.", "Stay on one topic.", "Use transition words (first, then, finally)."]
        case .essay:
            return ["Have an introduction and conclusion.", "Use at least one strong vocabulary word.", "Check spelling and punctuation."]
        }
    }
}

struct VocabularyWord: Identifiable, Hashable {
    let id = UUID()
    let word: String
    let meaning: String
    let example: String
}

// MARK: - ViewModel
@MainActor
final class WritingCoach: ObservableObject {
    @Published var stage: WritingStage = .simpleSentence
    @Published var inputText: String = ""
    @Published var feedback: String = ""
    @Published var score: Int = 0
    @Published var suggestedWords: [VocabularyWord] = []
    @Published var showVocabulary: Bool = true

    @Published var aiPrompt: String? = nil
    @Published var usedAISuggestionsLastCheck: Bool = false

    @Published var activeProfile: ChildProfile? = nil

    private let synthesizer = AVSpeechSynthesizer()
    
    private var reminderTask: Task<Void, Never>? = nil

    // Apple Intelligence (Foundation Models)
    private let aiSession: LanguageModelSession? = {
        let model = SystemLanguageModel.default
        guard case .available = model.availability else { return nil }
        let instructions = """
        You are a patient K-8 writing coach. Provide constructive, age-appropriate feedback.
        - Be encouraging and specific.
        - Suggest 1-3 concrete improvements.
        - Keep total response under 80 words.
        - If grammar or punctuation needs help, point it out with a short example.
        """
        return LanguageModelSession(instructions: instructions)
    }()

    @Published var aiAvailable: Bool = {
        let model = SystemLanguageModel.default
        if case .available = model.availability { return true }
        return false
    }()

    @Published var isAIWorking: Bool = false

    // Simple built-in word bank by level
    private let wordBank: [WritingStage: [VocabularyWord]] = [
        .simpleSentence: [
            VocabularyWord(word: "furry", meaning: "covered with soft hair", example: "The furry cat purred."),
            VocabularyWord(word: "swift", meaning: "fast; quick", example: "The swift dog ran.")
        ],
        .compoundSentence: [
            VocabularyWord(word: "however", meaning: "used to introduce a contrast", example: "I wanted to play; however, it rained."),
            VocabularyWord(word: "moreover", meaning: "in addition", example: "I finished my work; moreover, I helped my friend.")
        ],
        .complexSentence: [
            VocabularyWord(word: "although", meaning: "in spite of the fact that", example: "Although it was cold, we went outside."),
            VocabularyWord(word: "because", meaning: "for the reason that", example: "I smiled because I was proud.")
        ],
        .paragraph: [
            VocabularyWord(word: "adventure", meaning: "an exciting experience", example: "Our adventure at the park was unforgettable."),
            VocabularyWord(word: "vivid", meaning: "clear, detailed, and lively", example: "Use vivid words to paint a picture.")
        ],
        .essay: [
            VocabularyWord(word: "inspire", meaning: "to fill with the urge to do something", example: "My hero inspires me to be kind."),
            VocabularyWord(word: "perseverance", meaning: "continued effort despite difficulty", example: "Her perseverance helped her succeed.")
        ]
    ]

    func startGuidance() {
        let promptToSpeak = aiPrompt ?? stage.prompt
        speak(text: promptToSpeak)
        schedulePromptReminder()
    }
    
    private func schedulePromptReminder() {
        // Cancel any existing reminder
        reminderTask?.cancel()
        let currentPrompt = aiPrompt ?? stage.prompt
        reminderTask = Task { [weak self] in
            // Wait 45 seconds; cancel if task is canceled
            try? await Task.sleep(nanoseconds: 45 * 1_000_000_000)
            guard let self = self, !Task.isCancelled else { return }
            // Only remind if user hasn't started writing
            let trimmed = self.inputText.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                self.speak(text: currentPrompt)
            }
        }
    }
    
    func cancelPromptReminder() {
        reminderTask?.cancel()
        reminderTask = nil
    }

    func speak(text: String) {
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.95
        synthesizer.speak(utterance)
    }

    func generateAIFeedback() async {
        guard let session = aiSession else { return }
        let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            await MainActor.run { self.feedback = "Try writing something first." }
            return
        }
        isAIWorking = true
        defer { isAIWorking = false }
        do {
            let taskPrompt = """
            Current level: \(stage.title)
            Prompt: \(stage.prompt)
            Student writing:
            \(trimmed)

            Provide feedback that meets your instructions.
            """
            let response = try await session.respond(to: taskPrompt, options: GenerationOptions(temperature: 0.6))
            await MainActor.run {
                self.feedback = response.content.trimmingCharacters(in: .whitespacesAndNewlines)
            }
        } catch {
            await MainActor.run {
                self.feedback = "AI feedback unavailable right now. Please try again." }
        }
    }

    func regeneratePrompt() async {
        guard let session = aiSession else { return }
        isAIWorking = true
        defer { isAIWorking = false }
        do {
            let taskPrompt = """
            You are creating a kid-friendly writing prompt for \(stage.title).
            Requirements:
            - Clear, age-appropriate wording
            - Encourage creativity
            - One or two sentences max
            - Include the target skill for this level implicitly
            Return only the prompt text.
            """
            let response = try await session.respond(to: taskPrompt, options: GenerationOptions(temperature: 0.9))
            await MainActor.run {
                let suggestion = response.content.trimmingCharacters(in: .whitespacesAndNewlines)
                self.aiPrompt = suggestion
                self.feedback = "Suggested prompt: \(suggestion)"
                self.usedAISuggestionsLastCheck = true
                self.speak(text: suggestion)
                self.schedulePromptReminder()
            }
        } catch {
            await MainActor.run { self.feedback = "Could not generate a new prompt right now." }
        }
    }

    private func aiImprovementSuggestions(for text: String) async -> String? {
        guard let session = aiSession else { return nil }
        do {
            let prompt = """
            You are a K-8 writing coach. The student wrote the following at level: \(stage.title).
            Provide 3 concise, actionable suggestions to improve it, each starting with a bullet ("- ").
            Keep total under 60 words. Do not rewrite the student's answer.

            Text:
            \(text)
            """
            let response = try await session.respond(to: prompt, options: GenerationOptions(temperature: 0.4))
            return response.content.trimmingCharacters(in: .whitespacesAndNewlines)
        } catch {
            return nil
        }
    }

    func analyzeAndAdvance() {
        let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            feedback = "Try writing something first."
            speak(text: feedback)
            return
        }

        var points = 0
        var notes: [String] = []

        // Basic heuristics per stage
        switch stage {
        case .simpleSentence:
            if trimmed.first?.isUppercase == true { points += 1 } else { notes.append("Start with a capital letter.") }
            if [".", "!", "?"].contains(trimmed.last) { points += 1 } else { notes.append("End with punctuation.") }
            if trimmed.split(separator: " ").count >= 4 { points += 1 } else { notes.append("Add more detail (at least 4 words).") }
        case .compoundSentence:
            let hasConjunction = [" and ", " but ", " or ", "; however,", "; moreover,"].contains { trimmed.lowercased().contains($0) }
            if hasConjunction { points += 2 } else { notes.append("Use a conjunction to join two ideas.") }
            if trimmed.contains(",") || trimmed.contains(";") { points += 1 }
        case .complexSentence:
            let hasSub = ["because", "although", "when", "since", "while"].contains { trimmed.lowercased().contains($0) }
            if hasSub { points += 2 } else { notes.append("Use a subordinating word like 'because'.") }
            if trimmed.contains(",") { points += 1 }
        case .paragraph:
            let sentences = Self.sentences(in: trimmed)
            if sentences.count >= 3 { points += 2 } else { notes.append("Write at least 3 sentences.") }
            if Self.hasTransitions(in: trimmed) { points += 1 } else { notes.append("Try using transition words like 'first' or 'then'.") }
        case .essay:
            let sentences = Self.sentences(in: trimmed)
            if sentences.count >= 5 { points += 2 } else { notes.append("Aim for at least 5 sentences.") }
            if Self.hasIntroAndConclusion(in: trimmed) { points += 2 } else { notes.append("Add an introduction and a conclusion.") }
        }

        // Vocabulary bonus
        let levelWords = wordBank[stage] ?? []
        let usedWord = levelWords.first { trimmed.lowercased().contains($0.word.lowercased()) }
        if usedWord != nil { points += 1 }

        score += max(points, 0)

        // Determine thresholds
        let passNow: Bool = (stage == .essay) ? (points >= 3) : (points >= 2)

        if passNow {
            if usedAISuggestionsLastCheck {
                // Only auto-advance if the last attempt used AI suggestions (user acted on guidance)
                feedback = "Great job! You're ready for the next level."
                speak(text: feedback)
                usedAISuggestionsLastCheck = false
                goToNextStage()
            } else {
                // Encourage using AI suggestions for refinement before advancing
                feedback = "Nice work! Consider refining with the suggestions or try the AI prompt, then check again."
                speak(text: feedback)
            }
            updateSuggestions()
            return
        }

        // Not passing yet: produce richer feedback and a new prompt for retry at the same level
        Task { [stage, trimmed] in
            var suggestionText: String = notes.isEmpty ? "Let's improve this together." : notes.joined(separator: " ")
            if let ai = await aiImprovementSuggestions(for: trimmed) {
                suggestionText = ai
            }
            await MainActor.run {
                self.feedback = suggestionText
            }

            // Create a level-aligned fresh prompt to retry at the same level
            if let session = self.aiSession {
                do {
                    let promptGen = """
                    Create a single, concise, kid-friendly prompt for \(stage.title) that helps the student practice the target skill. One sentence only.
                    """
                    let resp = try await session.respond(to: promptGen, options: GenerationOptions(temperature: 0.8))
                    let suggestion = resp.content.trimmingCharacters(in: .whitespacesAndNewlines)
                    await MainActor.run {
                        self.aiPrompt = suggestion
                        self.usedAISuggestionsLastCheck = true
                        self.speak(text: suggestion)
                        self.schedulePromptReminder()
                    }
                } catch {
                    // Ignore prompt generation failure; feedback already provided
                }
            }
        }

        updateSuggestions()
    }

    func resetProgress() {
        stage = .simpleSentence
        inputText = ""
        feedback = ""
        score = 0
        aiPrompt = nil
        usedAISuggestionsLastCheck = false
        cancelPromptReminder()
        updateSuggestions()
    }

    func goToNextStage() {
        if let currentIndex = WritingStage.allCases.firstIndex(of: stage), currentIndex + 1 < WritingStage.allCases.count {
            stage = WritingStage.allCases[currentIndex + 1]
            inputText = ""
            feedback = ""
            aiPrompt = nil
            usedAISuggestionsLastCheck = false
            updateSuggestions()
            startGuidance()
        }
    }

    func updateSuggestions() {
        suggestedWords = wordBank[stage] ?? []
    }
    
    func attach(profile: ChildProfile?) {
        activeProfile = profile
        loadProgress()
    }

    func loadProgress() {
        guard let profile = activeProfile else { return }
        // Load summary from profile
        self.stage = WritingStage(rawValue: profile.lastStageRaw) ?? .simpleSentence
        self.score = profile.score
    }

    func saveProgress() {
        guard let profile = activeProfile else { return }
        profile.lastStageRaw = stage.rawValue
        profile.score = score
    }

    private static func sentences(in text: String) -> [String] {
        text.split(whereSeparator: { ".!?".contains($0) }).map { String($0) }
    }

    private static func hasTransitions(in text: String) -> Bool {
        let transitions = ["first", "then", "next", "finally", "after", "before"]
        return transitions.contains { text.lowercased().contains($0) }
    }

    private static func hasIntroAndConclusion(in text: String) -> Bool {
        let lower = text.lowercased()
        let introCues = ["i will", "this essay", "i'm going to", "in this"]
        let conclusionCues = ["in conclusion", "to sum up", "overall", "finally"]
        return introCues.contains { lower.contains($0) } && conclusionCues.contains { lower.contains($0) }
    }
}

// MARK: - Views
struct ContentView: View {
    let initialProfile: ChildProfile?

    init(initialProfile: ChildProfile? = nil) {
        self.initialProfile = initialProfile
    }
    
    @StateObject private var coach = WritingCoach()
    @FocusState private var isEditing: Bool

    @Environment(\.modelContext) private var modelContext

    var body: some View {
        NavigationStack {
            mainContent
                .navigationTitle("Writing Coach")
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Reset") { coach.resetProgress() }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            coach.startGuidance()
                        } label: {
                            Label("Guide Me", systemImage: "ear")
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            Task { await coach.generateAIFeedback() }
                        } label: {
                            Label(coach.aiAvailable ? "AI Check" : "AI Unavailable", systemImage: coach.aiAvailable ? "sparkles" : "exclamationmark.triangle")
                        }
                        .disabled(!coach.aiAvailable || coach.isAIWorking)
                    }
                }
        }
        .onAppear {
            coach.updateSuggestions()
            coach.attach(profile: initialProfile)
        }
    }

    private var mainContent: some View {
        VStack(spacing: 12) {
            LogoView().frame(maxWidth: .infinity, alignment: .center)
            stageHeader
            promptCard
            editorArea
            feedbackRow
            actionRow
        }
        .padding()
        .onChange(of: coach.stage) { _, _ in
            coach.saveProgress()
        }
        .onChange(of: coach.score) { _, _ in
            coach.saveProgress()
        }
    }

    private var stageHeader: some View {
        HStack {
            Text(coach.stage.title)
                .font(.headline)
            Spacer()
            Label("Score: \(coach.score)", systemImage: "star.fill")
                .foregroundStyle(.yellow)
        }
    }

    private var promptCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Prompt")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if let ai = coach.aiPrompt, !ai.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(ai)
                        .font(.title3)
                    Label("AI", systemImage: "sparkles")
                        .font(.caption)
                        .padding(4)
                        .background(.purple.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                }
            } else {
                Text(coach.stage.prompt)
                    .font(.title3)
            }
            HStack(spacing: 8) {
                if coach.aiAvailable {
                    Button {
                        Task { await coach.regeneratePrompt() }
                    } label: {
                        Label("Regenerate Prompt", systemImage: "sparkles")
                    }
                    .buttonStyle(.bordered)
                    .disabled(coach.isAIWorking)
                }
                if coach.isAIWorking {
                    ProgressView().controlSize(.small)
                }
            }
            if !coach.stage.targetHints.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(coach.stage.targetHints, id: \.self) { hint in
                            Text(hint)
                                .padding(8)
                                .background(.blue.opacity(0.1))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }
            }
        }
        .padding()
        .background(.thinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var editorArea: some View {
        HStack(alignment: .top, spacing: 12) {
            GroupBox("Your Writing") {
                TextEditor(text: $coach.inputText)
                    .focused($isEditing)
                    .onChange(of: coach.inputText) { _, newValue in
                        let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !trimmed.isEmpty {
                            coach.cancelPromptReminder()
                        }
                    }
                    .frame(minHeight: 140)
                    .overlay(alignment: .bottomTrailing) {
                        Button {
                            coach.speak(text: coach.inputText)
                        } label: {
                            Label("Read Aloud", systemImage: "speaker.wave.2.fill")
                                .labelStyle(.iconOnly)
                                .padding(6)
                        }
                        .buttonStyle(.bordered)
                        .padding(6)
                    }
            }

            if coach.showVocabulary {
                GroupBox("Vocabulary Assistant") {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(coach.suggestedWords) { vw in
                            VStack(alignment: .leading, spacing: 2) {
                                HStack {
                                    Text(vw.word).font(.headline)
                                    Spacer()
                                    Button {
                                        insertWord(vw.word)
                                    } label: {
                                        Image(systemName: "plus.circle.fill")
                                    }
                                    .buttonStyle(.plain)
                                }
                                Text(vw.meaning).font(.subheadline)
                                Text("Example: \(vw.example)")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(8)
                            .background(.green.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                    }
                    .frame(minWidth: 220)
                }
                .frame(maxWidth: 260)
            }
        }
    }

    private var feedbackRow: some View {
        HStack(alignment: .top, spacing: 8) {
            Label("Feedback", systemImage: "bubble.left.and.bubble.right")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if coach.aiAvailable {
                Label("AI", systemImage: "sparkles")
                    .font(.caption)
                    .padding(4)
                    .background(.purple.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            } else {
                Label("AI Off", systemImage: "bolt.slash")
                    .font(.caption)
                    .padding(4)
                    .background(.gray.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }
            Text(coach.feedback.isEmpty ? (coach.aiAvailable ? "Write your response, tap Check, or try an AI prompt." : "Write your response and tap Check.") : coach.feedback)
                .multilineTextAlignment(.leading)
            Spacer()
        }
        .padding(.horizontal, 4)
    }

    private var actionRow: some View {
        HStack {
            Button {
                coach.analyzeAndAdvance()
                isEditing = false
            } label: {
                Label("Check", systemImage: "checkmark.seal.fill")
            }
            .buttonStyle(.borderedProminent)

            Button {
                coach.goToNextStage()
            } label: {
                Label("Skip", systemImage: "forward.fill")
            }
            .buttonStyle(.bordered)

            Spacer()

            Toggle(isOn: $coach.showVocabulary) {
                Label("Vocabulary", systemImage: "book")
            }
            .toggleStyle(.switch)
        }
    }

    private func insertWord(_ word: String) {
        if coach.inputText.isEmpty {
            coach.inputText = word
        } else {
            coach.inputText += " " + word
        }
        isEditing = true
    }
}

#Preview {
    ContentView()
}
