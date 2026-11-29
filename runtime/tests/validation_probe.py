# -*- coding: utf-8 -*-
"""Prints the result of HMRC's submission validation for synthetic documents (no real data).

Basic PAYE Tools validates each FPS, EPS and NVR with HMRC's Schematron rules
(4Suite XPath and EXSLT) before it asks for the Government Gateway password.
The documents here are not complete, so the rules find errors: the errors
must be the same on both runtimes, and no rule may raise an exception.

Runs inside "rti shell" (Python 2.7) on either runtime:
    echo "execfile('validation_probe.py')" | rti shell
"""
from __future__ import print_function

import hashlib
from xml.etree import ElementTree as ET  # noqa: N817

from bptrti_submission.submissions import submission as S  # noqa: N812
from bptrti_submission.submissions import validation as V  # noqa: N812

ROOTS = {"FPS": "FullPaymentSubmission", "EPS": "EmployerPaymentSummary", "NVR": "NINOverificationRequest"}
TEMPLATE = (
    u"<GovTalkMessage><EnvelopeVersion>2.0</EnvelopeVersion>"
    u"<Header><MessageDetails><Class>HMRC-PAYE-RTI-%(type)s</Class><Qualifier>request</Qualifier>"
    u"<Function>submit</Function></MessageDetails><SenderDetails/></Header><GovTalkDetails><Keys>"
    u'<Key Type="TaxOfficeNumber">123</Key><Key Type="TaxOfficeReference">A123</Key></Keys></GovTalkDetails>'
    u'<Body><IRenvelope><IRheader><Keys><Key Type="TaxOfficeNumber">123</Key>'
    u'<Key Type="TaxOfficeReference">A123</Key></Keys>'
    u"<PeriodEnd>%(end)d-04-05</PeriodEnd><DefaultCurrency>GBP</DefaultCurrency><Sender>Employer</Sender></IRheader>"
    u"<%(root)s><EmpRefs><OfficeNo>123</OfficeNo><PayeRef>A123</PayeRef><AORef>123PA00012345</AORef></EmpRefs>"
    u"<RelatedTaxYear>%(related)s</RelatedTaxYear>%(extra)s</%(root)s></IRenvelope></Body></GovTalkMessage>"
)
EXTRAS = [
    u"",
    u"<Employee><EmployeeDetails><NINO>AB123456C</NINO><Name><Fore>Zoë</Fore><Sur>O'Neill</Sur></Name>"
    u"<BirthDate>1990-02-29</BirthDate><Gender>F</Gender></EmployeeDetails><Employment><PayId>1</PayId>"
    u"<Starter><StartDate>%(end)d-04-31</StartDate></Starter><FiguresToDate><TaxablePay>10.00</TaxablePay>"
    u"</FiguresToDate><Payment><PayFreq>M1</PayFreq><PmtDate>%(end)d-03-25T10:00:00Z</PmtDate>"
    u"<MonthNo>12</MonthNo><TaxCode>1257L</TaxCode><TaxablePay>-1</TaxablePay></Payment></Employment></Employee>",
    u"<NoPaymentDates><From>%(start)d-04-06</From><To>%(end)d-05-05+01:00</To></NoPaymentDates>",
]

results = []
completed = 0
for year in range(2016, 2027):
    for rtitype in ("FPS", "EPS", "NVR"):
        for index, extra in enumerate(EXTRAS):
            values = {"type": rtitype, "root": ROOTS[rtitype], "start": year, "end": year + 1,
                      "related": u"%02d-%02d" % (year % 100, (year + 1) % 100)}
            values["extra"] = extra % values
            try:
                doc = S.apply_namespaces(ET.fromstring((TEMPLATE % values).encode("utf-8")), year, rtitype)
                errors = sorted(V.validate_submission(doc, rtitype, year))
                text = u" | ".join(errors).encode("utf-8")
                completed += 1
            except Exception as error:  # noqa: BLE001 - the error text is part of the comparison
                errors, text = None, "EXC %r" % (error,)
            results.append((year, rtitype, index, text))
            count = "exception" if errors is None else "errors=%d" % len(errors)
            print("VALIDATION %d %s %d %s %s" % (year, rtitype, index, count, hashlib.sha256(text).hexdigest()))

print("VALIDATION_COMPLETED", completed, "of", len(results))
print("VALIDATION_SUMMARY", hashlib.sha256(repr(results)).hexdigest())
