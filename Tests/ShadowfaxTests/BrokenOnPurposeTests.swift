import Testing

/// Fails on purpose: the proof that a pull request with a broken test can't be merged. Never merged.
@Test
func `broken on purpose`() {
    #expect(1 + 1 == 3)
}
