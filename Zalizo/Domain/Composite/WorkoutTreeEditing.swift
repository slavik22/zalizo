import Foundation

/// Операції редагування дерева. Усі вони рекурсивні і працюють за `id`,
/// тому UI не мусить знати, на якій глибині лежить вузол.
extension Array where Element == WorkoutNode {

    func find(id: UUID) -> WorkoutNode? {
        for node in self {
            if node.id == id { return node }
            if case .block(let block) = node, let found = block.children.find(id: id) {
                return found
            }
        }
        return nil
    }

    /// Додає вузол у кінець блоку з `parentID` або в корінь, якщо `parentID == nil`.
    @discardableResult
    mutating func append(_ node: WorkoutNode, toBlock parentID: UUID?) -> Bool {
        guard let parentID else {
            append(node)
            return true
        }
        return mutateBlock(id: parentID) { $0.children.append(node) }
    }

    /// Замінює вузол з тим самим `id`.
    @discardableResult
    mutating func update(_ node: WorkoutNode) -> Bool {
        if let index = firstIndex(where: { $0.id == node.id }) {
            self[index] = node
            return true
        }
        return mutateChildren { $0.update(node) }
    }

    @discardableResult
    mutating func remove(id: UUID) -> Bool {
        if let index = firstIndex(where: { $0.id == id }) {
            remove(at: index)
            return true
        }
        return mutateChildren { $0.remove(id: id) }
    }

    /// Зсуває вузол серед його «братів» на `offset` позицій (−1 — вгору, +1 — вниз).
    @discardableResult
    mutating func move(id: UUID, by offset: Int) -> Bool {
        if let index = firstIndex(where: { $0.id == id }) {
            let target = index + offset
            guard indices.contains(target) else { return false }
            swapAt(index, target)
            return true
        }
        return mutateChildren { $0.move(id: id, by: offset) }
    }

    // MARK: - Helpers

    private mutating func mutateBlock(id: UUID, _ change: (inout RepeatBlock) -> Void) -> Bool {
        for index in indices {
            guard case .block(var block) = self[index] else { continue }
            if block.id == id {
                change(&block)
                self[index] = .block(block)
                return true
            }
            if block.children.mutateBlock(id: id, change) {
                self[index] = .block(block)
                return true
            }
        }
        return false
    }

    /// Застосовує операцію до дітей кожного блоку, доки вона не спрацює.
    private mutating func mutateChildren(_ operation: (inout [WorkoutNode]) -> Bool) -> Bool {
        for index in indices {
            guard case .block(var block) = self[index] else { continue }
            if operation(&block.children) {
                self[index] = .block(block)
                return true
            }
        }
        return false
    }
}

// MARK: - Outline для відображення дерева у плоскому списку

struct OutlineItem: Identifiable, Hashable {
    let node: WorkoutNode
    let depth: Int
    let parentID: UUID?
    var id: UUID { node.id }
}

extension Array where Element == WorkoutNode {
    func outline(depth: Int = 0, parentID: UUID? = nil) -> [OutlineItem] {
        flatMap { node -> [OutlineItem] in
            let item = OutlineItem(node: node, depth: depth, parentID: parentID)
            if case .block(let block) = node {
                return [item] + block.children.outline(depth: depth + 1, parentID: block.id)
            }
            return [item]
        }
    }
}
