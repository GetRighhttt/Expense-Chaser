//
//  Animation+BillMotion.swift
//  ExpenseTracker
//
//  Created by Stefan Bayne on 12/12/26.
//

import SwiftUI

extension Animation {
    static let billConfirmation = spring(response: 0.38, dampingFraction: 0.72)
}

extension AnyTransition {
    static var billPaidStamp: AnyTransition { scale(scale: 0.86).combined(with: .opacity) }
}
