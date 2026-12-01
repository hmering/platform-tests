#!/usr/bin/env python3
"""Checks the files of formats/fti-beta-v1.0 without the Java code (needs: pip install lxml elementpath).

1. every message template, filled with sample values, is valid against the schema of its message, and every
   fault-injection template that is meant to be schema-invalid is;
2. every test data set is valid as the data set of a data response (FTI010);
3. the identifier set platform/identifiers.xsl derives from every test data set is a valid identifier upload (FTI004);
4. the identifier expressions of format.properties give the same values on a data set and on its identifier set
   (what T-DAT-05 compares);
5. every test data set holds exactly the values of its counterpart in formats/ri-v0.5, apart from the documented
   differences (docs/fti-beta-v1.0.md).

Exit code 0 if all checks pass.
"""
import collections, glob, os, re, sys
import lxml.etree as E
import elementpath
from elementpath.xpath31 import XPath31Parser

FORMATS = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'formats')
F = os.path.join(FORMATS, 'fti-beta-v1.0')
SAMPLE = {'messageId': '0f6c30b4-89b5-41f1-a20a-3c9c0f2eb459', 'requestId': '17022113-89b5-41f1-bec0-3c9c0f2eb459',
          'referencedRequestId': '158a5343-9fb4-41f1-ba2a-3c9c0f2eb459', 'issueDateTime': '20261201193000+0000',
          'gateId': 'tstgate', 'platformId': 'pseudoplatform', 'datasetId': '550e8400-e29b-41d4-a716-446655440000',
          'status': '404', 'description': 'not found', 'message': 'hello', 'requesterCountry': 'EE'}
# Templates that must NOT be schema-valid
INVALID = {'data-request-invalid', 'data-request-missing-request-id', 'data-request-unknown-subset',
           'follow-up-invalid', 'follow-up-missing-request-id'}
# Leaf values of ri-v0.5 that this format does not carry or carries as another code (see docs/fti-beta-v1.0.md)
NOT_CARRIED = {'dangerousGoodsIndicator'}
RECODED = {'31': '3100'}

failures = []
_schemas = {}


def properties():
    props = {}
    for line in open(os.path.join(F, 'format.properties'), encoding='utf-8').read().replace('\\\n', '').splitlines():
        if line.strip() and not line.startswith('#') and '=' in line:
            key, value = line.split('=', 1)
            props[key.strip()] = value.strip()
    return props


def validate(xml, kind_xsd):
    if kind_xsd not in _schemas:
        _schemas[kind_xsd] = E.XMLSchema(E.parse(os.path.join(F, kind_xsd)))
    schema = _schemas[kind_xsd]
    ok = schema.validate(E.fromstring(xml.encode('utf-8')))
    return ok, [str(e.message) for e in schema.error_log]


def render(template, identifiers='', dataset='', subsets=('EU01', 'EU02')):
    t = template.replace('{{{identifiers}}}', identifiers).replace('{{{dataset}}}', dataset)
    t = re.sub(r'\{\{#subsetIds\}\}(.*?)\{\{/subsetIds\}\}',
               lambda m: ''.join(m.group(1).replace('{{.}}', s) for s in subsets), t)
    return re.sub(r'\{\{(\w+)\}\}', lambda m: SAMPLE[m.group(1)], t)


def body(path_or_tree):
    text = open(path_or_tree, encoding='utf-8').read() if isinstance(path_or_tree, str) else str(path_or_tree)
    return re.sub(r'<\?xml[^>]*\?>\s*', '', text)


def detached(element):
    """The element as root of a document of its own, so that expressions are evaluated relative to it."""
    return E.fromstring(E.tostring(element))


def check(condition, message):
    print(('ok    ' if condition else 'FAIL  ') + message)
    if not condition:
        failures.append(message)


def main():
    props = properties()
    ns = {k.split('.', 1)[1]: v for k, v in props.items() if k.startswith('namespace.')}
    ns['xs'] = 'http://www.w3.org/2001/XMLSchema'
    xsd_of_root = {props['kind.' + k.split('.')[-1]].split(':')[1]: v for k, v in props.items()
                   if k.startswith('validation.xsd.')}
    derive = E.XSLT(E.parse(os.path.join(F, props['identifiers.derivation'])))
    datasets = sorted(glob.glob(os.path.join(F, 'testdata', '*.xml')))
    sample_dataset = body(datasets[0])
    sample_identifiers = body(derive(E.parse(datasets[0])))

    for path in sorted(glob.glob(os.path.join(F, 'templates', '*.xml'))):
        name = os.path.basename(path)[:-4]
        xml = render(open(path, encoding='utf-8').read(), sample_identifiers, sample_dataset)
        root = E.QName(E.fromstring(xml.encode('utf-8'))).localname
        ok, errors = validate(xml, xsd_of_root[root])
        check(ok != (name in INVALID), f'template {name}: {"schema-invalid as intended" if name in INVALID else "valid"}'
              + ('' if ok != (name in INVALID) else ' - ' + '; '.join(errors[:2])))

    response = open(os.path.join(F, 'templates', 'data-response-success.xml'), encoding='utf-8').read()
    upload = open(os.path.join(F, 'templates', 'identifier-upload.xml'), encoding='utf-8').read()
    for path in datasets:
        name = os.path.basename(path)
        ok, errors = validate(render(response, dataset=body(path), subsets=('EU01',)), props['validation.xsd.DATA_RESPONSE'])
        check(ok, f'test data {name}: valid data set of FTI010' + ('' if ok else ' - ' + '; '.join(errors[:2])))
        identifiers = derive(E.parse(path))
        ok, errors = validate(render(upload, identifiers=body(identifiers)), props['validation.xsd.IDENTIFIER_UPLOAD'])
        check(ok, f'test data {name}: derived identifier set is a valid upload of FTI004'
              + ('' if ok else ' - ' + '; '.join(errors[:2])))
        differing = []
        for key, expression in props.items():
            if key.startswith('identifier.'):
                a, b = (elementpath.select(doc, expression, namespaces=ns, parser=XPath31Parser)
                        for doc in (detached(E.parse(path).getroot()), detached(identifiers.getroot())))
                a, b = (sorted(str(v) for v in (x if isinstance(x, list) else [x])) for x in (a, b))
                if a != b:
                    differing.append(f'{key}: data set {a}, upload {b}')
        check(not differing, f'test data {name}: identifier values of data set and upload are equal'
              + ('' if not differing else ' - ' + '; '.join(differing)))
        source = os.path.join(FORMATS, 'ri-v0.5', 'testdata', name)
        if os.path.exists(source):
            def leaves(root, skip=()):
                return collections.Counter(RECODED.get((e.text or '').strip(), (e.text or '').strip()) if skip else (e.text or '').strip()
                                           for e in root.iter() if isinstance(e.tag, str) and len(e) == 0
                                           and E.QName(e).localname not in skip)
            a, b = leaves(E.parse(source).getroot(), NOT_CARRIED), leaves(E.parse(path).getroot())
            check(a == b, f'test data {name}: same values as formats/ri-v0.5/testdata/{name}'
                  + ('' if a == b else f' - only in ri-v0.5: {dict(a - b)}, only here: {dict(b - a)}'))

    print(f'\n{len(failures)} check(s) failed' if failures else '\nAll checks passed')
    return 1 if failures else 0


if __name__ == '__main__':
    sys.exit(main())
