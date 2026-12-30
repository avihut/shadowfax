import Foundation

/// A made-up trip. No place, person or route here is real.
struct Trip: Identifiable, Hashable {
    let id: Int
    let name: String
    let date: Date
    let distance: Measurement<UnitLength>
    let climb: Measurement<UnitLength>
    let notes: String

    init(id: Int, name: String, month: Int, day: Int, kilometres: Double, climbMetres: Double, notes: String) {
        self.id = id
        self.name = name
        let components = DateComponents(year: 2026, month: month, day: day, hour: 12)
        date = Calendar(identifier: .gregorian).date(from: components) ?? .distantPast
        distance = Measurement(value: kilometres, unit: .kilometers)
        climb = Measurement(value: climbMetres, unit: .meters)
        self.notes = notes
    }

    static let samples = [
        Trip(
            id: 1, name: "Otterglass Loop", month: 12, day: 19, kilometres: 8.4, climbMetres: 210,
            notes: "Frost on the boardwalk until late morning.",
        ),
        Trip(
            id: 2, name: "Thimble Ridge", month: 11, day: 28, kilometres: 13.1, climbMetres: 640,
            notes: "Windy at the top. Bring the warm hat next time.",
        ),
        Trip(
            id: 3, name: "Quillwort Marsh", month: 11, day: 7, kilometres: 5.2, climbMetres: 35,
            notes: "Flat and muddy. The second footbridge is loose.",
        ),
        Trip(
            id: 4, name: "Marmalade Pass", month: 10, day: 17, kilometres: 19.6, climbMetres: 910,
            notes: "A long day. Water at the halfway hut.",
        ),
        Trip(
            id: 5, name: "Sleepy Kettle Falls", month: 9, day: 26, kilometres: 6.8, climbMetres: 180,
            notes: "Loud after the rain.",
        ),
    ]
}
