import unittest
from scripts.irs_discovery import filing_from_xml,topic,amt

MEMBER='202612349349100001_public.xml'
ORG='''<GrantOrContributionPdDurYrGrp><RecipientBusinessName><BusinessNameLine1Txt>Fixture Organization</BusinessNameLine1Txt></RecipientBusinessName><RecipientUSAddress><AddressLine1Txt>DO NOT STORE</AddressLine1Txt><CityNm>MIAMI</CityNm><StateAbbreviationCd>FL</StateAbbreviationCd><ZIPCd>33101</ZIPCd></RecipientUSAddress><GrantOrContributionPurposeTxt>Education for students</GrantOrContributionPurposeTxt><Amt>15000</Amt></GrantOrContributionPdDurYrGrp>'''
PERSON='''<GrantOrContributionPdDurYrGrp><RecipientPersonNm>Fixture Individual</RecipientPersonNm><RecipientUSAddress><CityNm>MIAMI</CityNm><StateAbbreviationCd>FL</StateAbbreviationCd></RecipientUSAddress><Amt>800</Amt></GrantOrContributionPdDurYrGrp>'''
FUTURE=ORG.replace('GrantOrContributionPdDurYrGrp','GrantOrContriApprvForFutGrp').replace('15000','99000')
FOREIGN=ORG.replace('<RecipientUSAddress>','<RecipientForeignAddress>').replace('</RecipientUSAddress>','</RecipientForeignAddress>')

def xml(awards):
    return (f'''<?xml version="1.0" encoding="utf-8"?><Return xmlns="http://www.irs.gov/efile"><ReturnHeader><TaxPeriodEndDt>2025-12-31</TaxPeriodEndDt><Filer><EIN>123456789</EIN><BusinessName><BusinessNameLine1Txt>Fixture Foundation</BusinessNameLine1Txt></BusinessName></Filer></ReturnHeader><ReturnData><IRS990PF><SupplementaryInformationGrp><OnlyContriToPreselectedInd>X</OnlyContriToPreselectedInd><TotalGrantOrContriPdDurYrAmt>15800</TotalGrantOrContriPdDurYrAmt>{awards}</SupplementaryInformationGrp></IRS990PF></ReturnData></Return>''').encode()

class DiscoveryTests(unittest.TestCase):
    def test_paid_organization_only(self):
        f=filing_from_xml(xml(ORG+PERSON+FUTURE+FOREIGN),MEMBER)
        self.assertEqual(f['ein'],'123456789')
        self.assertEqual(f['tax_end'],'2025-12-31')
        self.assertTrue(f['preselected'])
        self.assertEqual(f['reported_paid'],'15800')
        self.assertEqual(f['rows_seen'],3)
        self.assertEqual(f['rows_excluded'],2)
        self.assertEqual(f['awards'],[dict(row_number=1,recipient='Fixture Organization',city='MIAMI',state='FL',amount='15000',topic='education')])
        self.assertNotIn('DO NOT STORE',str(f));self.assertNotIn('Fixture Individual',str(f));self.assertNotIn('99000',str(f));self.assertNotIn('Education for students',str(f))
    def test_reject_disallowed_or_malformed(self):
        self.assertIsNone(filing_from_xml(b'<!DOCTYPE Return [<!ENTITY x "bad">]>'+xml(ORG),MEMBER))
        self.assertIsNone(filing_from_xml(b'<Return/>',MEMBER))
        self.assertIsNone(filing_from_xml(xml(ORG),'untrusted.xml'))
        self.assertIsNone(filing_from_xml(xml(ORG).replace(b'IRS990PF',b'IRS990'),MEMBER))
    def test_category_and_amount(self):
        self.assertEqual(topic('FOOD BANK'),'food security');self.assertEqual(topic('unknown'),'other / unspecified')
        self.assertIsNone(amt('-5'));self.assertIsNone(amt('NaN'));self.assertIsNone(amt('99999999999999'));self.assertEqual(amt('25.50'),'25.50')
    def test_truncation_is_explicit(self):
        f=filing_from_xml(xml(ORG*1001),MEMBER)
        self.assertEqual(len(f['awards']),1000);self.assertTrue(f['truncated']);self.assertEqual(f['rows_excluded'],1)

if __name__=='__main__': unittest.main()
