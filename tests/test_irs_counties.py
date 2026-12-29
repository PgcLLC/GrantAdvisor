import unittest
from scripts.irs_counties import city_name,parse_reference

COUNTIES=b'STATE|STATEFP|COUNTYFP|COUNTYNS|COUNTYNAME|CLASSFP|FUNCSTAT\nFL|12|086|0|Miami-Dade County|H1|A\nFL|12|011|0|Broward County|H1|A\nPR|72|001|0|Adjuntas Municipio|H1|A\n'
PLACES=b'STATE|STATEFP|COUNTYFP|COUNTYNAME|PLACEFP|PLACENS|PLACENAME|TYPE|CLASSFP|FUNCSTAT\nFL|12|086|Miami-Dade County|45000|0|Miami city|INCORPORATED PLACE|C1|A\nFL|12|086|Miami-Dade County|98765|0|Shared CDP|CENSUS DESIGNATED PLACE|U1|S\nFL|12|011|Broward County|98765|0|Shared CDP|CENSUS DESIGNATED PLACE|U1|S\nPR|72|001|Adjuntas Municipio|00001|0|Example zona urbana|CENSUS DESIGNATED PLACE|U1|S\n'

class CountyReferenceTests(unittest.TestCase):
    def test_suffixes(self):
        self.assertEqual(city_name('Kansas City city'),'Kansas City')
        self.assertEqual(city_name('Juneau city and borough'),'Juneau')
        self.assertEqual(city_name('Nashville-Davidson metropolitan government (balance)'),'Nashville-Davidson')
        self.assertEqual(city_name('Miami Beach city'),'Miami Beach')
        self.assertEqual(city_name('City of Example city'),'City of Example')
    def test_crosswalk_preserves_ambiguity_and_fips(self):
        c,p=parse_reference(COUNTIES,PLACES)
        self.assertEqual(len(c),2)
        self.assertEqual({r['fips'] for r in p if r['city']=='Shared'},{'12086','12011'})
        self.assertEqual(len(p),3)
    def test_fails_wrong_state_or_county(self):
        with self.assertRaises(ValueError): parse_reference(COUNTIES,PLACES.replace(b'FL|12|086',b'FL|12|999'))
    def test_fails_missing_columns(self):
        with self.assertRaises(ValueError): parse_reference(b'STATE|STATEFP\nFL|12\n',PLACES)
    def test_conflict(self):
        with self.assertRaises(ValueError): parse_reference(COUNTIES,PLACES+PLACES.splitlines()[1].replace(b'Miami city',b'Other city')+b'\n')

if __name__=='__main__': unittest.main()
