import Foundation

@main struct Tests {
  static func main() throws {
    let deck = Deck()
    let n = demo[0]
    deck.mark(n, "Picks", deck.filtered)
    precondition(deck.filtered.count == 3 && deck.picks.count == 1)
    deck.tab = 2
    deck.q = "PAVEMENT"
    precondition(deck.filtered.first?.id == n.id)
    deck.q = ""
    deck.mark(n, "Archive", deck.filtered)
    let data = try JSONEncoder().encode(deck.history)
    deck.history = try JSONDecoder().decode(History.self, from: data)
    deck.undo()
    precondition(deck.tab == 2 && deck.cursor == n.id && deck.picks.count == 1)
    deck.undo()
    precondition(deck.tab == 0 && deck.filtered.count == 4 && deck.picks.isEmpty)
    deck.mark(n, "Later", deck.filtered)
    precondition(deck.filtered.count == 3 && deck.picks.isEmpty)
    deck.history = try JSONDecoder().decode(History.self, from: JSONEncoder().encode(deck.history))
    deck.tab = 4
    precondition(deck.filtered.first?.id == n.id)
    deck.mark(n, "Picks", deck.filtered)
    precondition(deck.picks.count == 1 && deck.filtered.isEmpty)
    deck.undo()
    precondition(deck.tab == 4 && deck.picks.isEmpty && deck.filtered.count == 1)
    deck.undo()
    precondition(deck.tab == 0 && deck.filtered.count == 4)
    print("Later, search, review, history and undo passed.")
  }
}
