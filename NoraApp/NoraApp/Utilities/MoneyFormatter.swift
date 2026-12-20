//
//  MoneyFormatter.swift
//  NoraApp
//
//  Created by Codex on 16/05/26.
//

import Foundation

enum MoneyFormatter {
    static func string(_ amount: Decimal, currencyCode: String = NoraDefaults.currency) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currencyCode
        formatter.locale = Locale(identifier: "it_IT")
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2

        return formatter.string(from: NSDecimalNumber(decimal: amount)) ?? "\(amount)"
    }
}
