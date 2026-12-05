import ChronoCore
import Testing

@Suite("TagOrder (spec tags D9)")
struct TagOrderTests {
    private static func make(_ name: String, _ order: Int, archived: Bool = false) -> ChronoCore.Tag {
        ChronoCore.Tag(name: name, colorHex: "#ff6b35", sortOrder: order, isArchived: archived)
    }

    private let a = make("a", 0)
    private let b = make("b", 1)
    private let old = make("old", 2, archived: true)
    private let c = make("c", 3)
    private var tags: [ChronoCore.Tag] { [a, b, old, c] }

    @Test("Dragging the third active card onto the first puts it first; the archived tag keeps its place")
    func ontoEarlier() {
        #expect(TagOrder.moving(c.id, onto: a.id, in: tags) == [c.id, a.id, old.id, b.id])
    }

    @Test("Dragging a card onto a later one takes that position")
    func ontoLater() {
        #expect(TagOrder.moving(a.id, onto: c.id, in: tags) == [b.id, c.id, old.id, a.id])
    }

    @Test("Nothing moves onto itself, an archived tag or an unknown one")
    func noOp() {
        #expect(TagOrder.moving(a.id, onto: a.id, in: tags) == nil)
        #expect(TagOrder.moving(old.id, onto: a.id, in: tags) == nil)
        #expect(TagOrder.moving(a.id, onto: old.id, in: tags) == nil)
        #expect(TagOrder.moving(ChronoCore.Tag.ID(), onto: a.id, in: tags) == nil)
    }

    @Test("Neighbours skip archived tags and stop at the ends")
    func neighbors() {
        #expect(TagOrder.neighbor(of: b.id, by: 1, in: tags) == c.id)
        #expect(TagOrder.neighbor(of: c.id, by: -1, in: tags) == b.id)
        #expect(TagOrder.neighbor(of: a.id, by: -1, in: tags) == nil)
        #expect(TagOrder.neighbor(of: c.id, by: 1, in: tags) == nil)
        #expect(TagOrder.neighbor(of: old.id, by: 1, in: tags) == nil)
    }
}
