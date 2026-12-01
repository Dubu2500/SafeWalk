import math
import unittest
from demo_emulador import deviation, distance, sample_route, segment_distance, validate_route


class DemoTest(unittest.TestCase):
    points = [[-103.3475, 20.6767], [-103.3535, 20.6767]]

    def payload(self, meters=625, points=None):
        return {'features': [{'geometry': {'coordinates': points or self.points}, 'properties': {'summary': {'distance': meters}}}]}

    def test_short_route(self):
        self.assertEqual(validate_route(self.payload())[1], 625)

    def test_thousands_of_kilometers_rejected(self):
        with self.assertRaises(ValueError):
            validate_route(self.payload(3000000))

    def test_nan_rejected(self):
        with self.assertRaises(ValueError):
            validate_route(self.payload(points=[[math.nan, 20], [-103, 20]]))

    def test_wrong_coordinates_rejected(self):
        with self.assertRaises(ValueError):
            validate_route(self.payload(points=[[20, -103], [21, -104]]))

    def test_sampling_preserves_endpoints(self):
        sampled = sample_route(self.points)
        self.assertEqual(sampled[0], self.points[0])
        self.assertEqual(sampled[-1], self.points[-1])
        self.assertTrue(all(distance(a, b) <= 14.01 for a, b in zip(sampled, sampled[1:])))

    def test_three_distinct_off_route_fixes(self):
        fixes = deviation(self.points)
        self.assertEqual(len(fixes), 3)
        self.assertTrue(all(segment_distance(p, *self.points) >= 100 for p in fixes))
        self.assertTrue(all(distance(a, b) > 10 for a, b in zip(fixes, fixes[1:])))

    def test_on_route_distance_zero(self):
        self.assertAlmostEqual(segment_distance(self.points[0], *self.points), 0)

    def test_spacing_validation(self):
        with self.assertRaises(ValueError):
            sample_route(self.points, 0)


if __name__ == '__main__':
    unittest.main()
