//
//  TransactionFeedback.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import AVFoundation
import UIKit

@MainActor
final class TransactionFeedback {
    private var player: AVAudioPlayer?

    func saved(sound: Bool) {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        UIAccessibility.post(notification: .announcement, argument: "Expense saved")
        guard sound, let url = Bundle.main.url(forResource: "ca-ching", withExtension: "wav") else {
            return
        }

        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)
            player?.stop()
            player = try AVAudioPlayer(contentsOf: url)
            player?.play()
        } catch {
            // Visible confirmation remains available when audio is unavailable.
        }
    }

    func stop() { player?.stop() }
}
