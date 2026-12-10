//
//  CategoryIconCatalog.swift
//  MoneyFlow
//

import CoreData
import Observation
import SwiftUI

/// One icon a category (or goal) can have. `key` is stable and shared with the Android app,
/// so a choice made on one phone shows the same icon on the other.
struct CategoryIconOption: Identifiable, Hashable {
    let key: String
    let title: String
    /// An SF Symbol name.
    let symbol: String
    var keywords = ""

    var id: String { key }

    func matches(_ query: String) -> Bool {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        return q.isEmpty || title.lowercased().contains(q) || keywords.contains(q) || key.contains(q)
    }
}

struct CategoryIconGroup: Identifiable {
    let title: String
    let options: [CategoryIconOption]
    var id: String { title }
}

/// Every icon offered when choosing a category's icon, grouped like the Android app.
///
/// SF Symbols has no pizza, noodle bowl, croissant, ice cream or piggy bank, so those use the
/// closest shape: a slice for pizza, a steaming bowl for noodles, an oven for bakery, a cake for
/// dessert and a bank with a dollar sign for savings.
enum CategoryIconCatalog {
    /// Symbols that only exist from iOS 18, with the nearest older one as a fallback.
    private enum Symbols {
        static var noodles: String {
            if #available(iOS 18, *) { return "cup.and.heat.waves.fill" }
            return "frying.pan.fill"
        }

        static var savings: String {
            if #available(iOS 18, *) { return "dollarsign.bank.building.fill" }
            return "dollarsign.circle.fill"
        }
    }

    static let groups: [CategoryIconGroup] = [
        CategoryIconGroup(title: "Food and drink", options: [
            .init(key: "restaurant", title: "Restaurant", symbol: "fork.knife", keywords: "food dining eat meal"),
            .init(key: "groceries", title: "Groceries", symbol: "basket.fill", keywords: "market supermarket basket"),
            .init(key: "cafe", title: "Coffee", symbol: "cup.and.saucer.fill", keywords: "cafe tea drink"),
            .init(key: "fastfood", title: "Fast food", symbol: "takeoutbag.and.cup.and.straw.fill", keywords: "burger snack"),
            .init(key: "pizza", title: "Pizza", symbol: "arrowtriangle.down.fill", keywords: "food takeaway"),
            .init(key: "ramen", title: "Noodles", symbol: Symbols.noodles, keywords: "ramen soup food"),
            .init(key: "bakery", title: "Bakery", symbol: "oven.fill", keywords: "bread pastry"),
            .init(key: "icecream", title: "Dessert", symbol: "birthday.cake.fill", keywords: "ice cream sweet"),
            .init(key: "bar", title: "Drinks", symbol: "wineglass.fill", keywords: "bar alcohol party")
        ]),
        CategoryIconGroup(title: "Shopping", options: [
            .init(key: "shopping_bag", title: "Shopping", symbol: "bag.fill", keywords: "bag store"),
            .init(key: "cart", title: "Cart", symbol: "cart.fill", keywords: "shop online"),
            .init(key: "clothes", title: "Clothes", symbol: "tshirt.fill", keywords: "fashion wear dress"),
            .init(key: "jewellery", title: "Jewellery", symbol: "diamond.fill", keywords: "diamond gold jewelry"),
            .init(key: "phone", title: "Phone", symbol: "iphone", keywords: "mobile recharge gadget"),
            .init(key: "laptop", title: "Electronics", symbol: "laptopcomputer", keywords: "computer gadget business freelance"),
            .init(key: "furniture", title: "Furniture", symbol: "sofa.fill", keywords: "home decor chair"),
            .init(key: "tag", title: "Tag", symbol: "tag.fill", keywords: "label price sale")
        ]),
        CategoryIconGroup(title: "Home and bills", options: [
            .init(key: "home", title: "Home", symbol: "house.fill", keywords: "rent house"),
            .init(key: "bolt", title: "Electricity", symbol: "bolt.fill", keywords: "bills power utilities"),
            .init(key: "water", title: "Water", symbol: "drop.fill", keywords: "bills utilities"),
            .init(key: "gas", title: "Gas", symbol: "flame.fill", keywords: "cooking bills fire"),
            .init(key: "wifi", title: "Internet", symbol: "wifi", keywords: "wifi broadband"),
            .init(key: "tv", title: "TV", symbol: "tv.fill", keywords: "cable streaming subscription"),
            .init(key: "repairs", title: "Repairs", symbol: "wrench.and.screwdriver.fill", keywords: "maintenance tools"),
            .init(key: "cleaning", title: "Cleaning", symbol: "bubbles.and.sparkles.fill", keywords: "maid laundry"),
            .init(key: "receipt", title: "Bills", symbol: "doc.plaintext.fill", keywords: "invoice receipt")
        ]),
        CategoryIconGroup(title: "Transport and travel", options: [
            .init(key: "car", title: "Car", symbol: "car.fill", keywords: "transport drive"),
            .init(key: "bus", title: "Bus", symbol: "bus.fill", keywords: "transport commute"),
            .init(key: "train", title: "Train", symbol: "tram.fill", keywords: "metro rail transport"),
            .init(key: "bike", title: "Motorbike", symbol: "scooter", keywords: "bike scooter transport"),
            .init(key: "taxi", title: "Taxi", symbol: "car.side.fill", keywords: "ride uber cab"),
            .init(key: "fuel", title: "Fuel", symbol: "fuelpump.fill", keywords: "petrol gas station"),
            .init(key: "parking", title: "Parking", symbol: "parkingsign.circle.fill", keywords: "car"),
            .init(key: "flight", title: "Flight", symbol: "airplane", keywords: "travel plane trip"),
            .init(key: "hotel", title: "Hotel", symbol: "bed.double.fill", keywords: "travel stay"),
            .init(key: "luggage", title: "Trip", symbol: "suitcase.fill", keywords: "travel holiday vacation")
        ]),
        CategoryIconGroup(title: "Health and lifestyle", options: [
            .init(key: "favorite", title: "Health", symbol: "heart.fill", keywords: "heart love care"),
            .init(key: "hospital", title: "Hospital", symbol: "cross.case.fill", keywords: "doctor medical"),
            .init(key: "medicine", title: "Medicine", symbol: "pills.fill", keywords: "pharmacy pills"),
            .init(key: "fitness", title: "Fitness", symbol: "dumbbell.fill", keywords: "gym sport workout"),
            .init(key: "wellness", title: "Wellness", symbol: "figure.mind.and.body", keywords: "yoga meditation"),
            .init(key: "spa", title: "Beauty", symbol: "leaf.fill", keywords: "spa salon care"),
            .init(key: "haircut", title: "Haircut", symbol: "scissors", keywords: "salon barber"),
            .init(key: "smoking", title: "Smoking", symbol: "smoke.fill", keywords: "cigarette cig tobacco"),
            .init(key: "pets", title: "Pets", symbol: "pawprint.fill", keywords: "dog cat animal"),
            .init(key: "kids", title: "Kids", symbol: "figure.and.child.holdinghands", keywords: "child baby family")
        ]),
        CategoryIconGroup(title: "Fun and learning", options: [
            .init(key: "movie", title: "Movies", symbol: "film.fill", keywords: "entertainment cinema film"),
            .init(key: "games", title: "Games", symbol: "gamecontroller.fill", keywords: "gaming entertainment"),
            .init(key: "music", title: "Music", symbol: "music.note", keywords: "concert song"),
            .init(key: "sports", title: "Sports", symbol: "soccerball", keywords: "football game"),
            .init(key: "party", title: "Party", symbol: "party.popper.fill", keywords: "celebration event"),
            .init(key: "outdoors", title: "Outdoors", symbol: "tree.fill", keywords: "park nature"),
            .init(key: "camera", title: "Photography", symbol: "camera.fill", keywords: "camera photo"),
            .init(key: "art", title: "Hobbies", symbol: "paintbrush.fill", keywords: "art craft paint"),
            .init(key: "book", title: "Books", symbol: "book.fill", keywords: "education reading"),
            .init(key: "school", title: "School", symbol: "graduationcap.fill", keywords: "education tuition course")
        ]),
        CategoryIconGroup(title: "Money and work", options: [
            .init(key: "chart", title: "Investment", symbol: "chart.line.uptrend.xyaxis", keywords: "stocks invest trading"),
            .init(key: "savings", title: "Savings", symbol: Symbols.savings, keywords: "piggy bank save"),
            .init(key: "payments", title: "Cash", symbol: "banknote.fill", keywords: "money loan notes"),
            .init(key: "bank", title: "Bank", symbol: "building.columns.fill", keywords: "account finance"),
            .init(key: "card", title: "Card", symbol: "creditcard.fill", keywords: "credit debit"),
            .init(key: "work", title: "Salary", symbol: "case.fill", keywords: "job income work"),
            .init(key: "business", title: "Business", symbol: "briefcase.fill", keywords: "office company"),
            .init(key: "percent", title: "Interest", symbol: "percent", keywords: "rate profit"),
            .init(key: "gift", title: "Gift", symbol: "gift.fill", keywords: "present"),
            .init(key: "charity", title: "Charity", symbol: "hand.raised.fill", keywords: "donation zakat help"),
            .init(key: "undo", title: "Refund", symbol: "arrow.uturn.backward", keywords: "return money back"),
            .init(key: "swap", title: "Transfer", symbol: "arrow.left.arrow.right", keywords: "move exchange"),
            .init(key: "grid", title: "Other", symbol: "square.grid.2x2.fill", keywords: "misc more")
        ])
    ]

    private static let byKey: [String: CategoryIconOption] = Dictionary(
        groups.flatMap(\.options).map { ($0.key, $0) },
        uniquingKeysWith: { first, _ in first }
    )

    static func option(_ key: String?) -> CategoryIconOption? {
        guard let key else { return nil }
        return byKey[key]
    }

    /// Groups narrowed to icons matching `query`; empty groups are dropped.
    static func search(_ query: String) -> [CategoryIconGroup] {
        groups
            .map { CategoryIconGroup(title: $0.title, options: $0.options.filter { $0.matches(query) }) }
            .filter { !$0.options.isEmpty }
    }

    /// A sensible icon for a name nobody picked one for, so built-in categories look right out of the box.
    static func suggestedKey(for name: String) -> String {
        switch name.trimmingCharacters(in: .whitespaces).lowercased() {
        case "food", "dining": return "restaurant"
        case "groceries": return "groceries"
        case "transport": return "car"
        case "travel": return "flight"
        case "entertainment": return "movie"
        case "shopping": return "shopping_bag"
        case "bills", "utilities": return "bolt"
        case "rent": return "home"
        case "health": return "favorite"
        case "education": return "book"
        case "investment", "investments": return "chart"
        case "loan": return "payments"
        case "salary", "income": return "work"
        case "business", "freelance": return "laptop"
        case "gift", "gifts": return "gift"
        case "interest": return "percent"
        case "refund": return "undo"
        case "transfer": return "swap"
        case "goal saving", "goal withdrawal", "savings": return "savings"
        case "other", "more": return "grid"
        default: return "tag"
        }
    }
}

/// The icon each category was given in Settings, keyed by lower-cased category name.
///
/// Observable, so any view that draws a category icon redraws when a choice changes — on this
/// phone or one arriving from cloud sync.
@Observable
final class CategoryIconStore {
    static let shared = CategoryIconStore()

    private(set) var choices: [String: String] = [:]
    @ObservationIgnored private var changeObserver: NSObjectProtocol?

    init(context: NSManagedObjectContext = PersistenceController.shared.viewContext) {
        reload(from: context)
        changeObserver = NotificationCenter.default.addObserver(
            forName: .NSManagedObjectContextObjectsDidChange,
            object: context,
            queue: .main
        ) { [weak self] note in
            let keys = [NSInsertedObjectsKey, NSUpdatedObjectsKey, NSDeletedObjectsKey, NSRefreshedObjectsKey]
            let touchesIcons = keys.contains { key in
                (note.userInfo?[key] as? Set<NSManagedObject>)?.contains { $0 is CategoryIcon } == true
            }
            if touchesIcons { self?.reload(from: context) }
        }
    }

    func reload(from context: NSManagedObjectContext = PersistenceController.shared.viewContext) {
        let request: NSFetchRequest<CategoryIcon> = CategoryIcon.fetchRequest()
        let icons = (try? context.fetch(request)) ?? []
        choices = Dictionary(
            icons.compactMap { icon in icon.name.map { ($0, icon.iconKey ?? "") } },
            uniquingKeysWith: { first, _ in first }
        )
    }
}
