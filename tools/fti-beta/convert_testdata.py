"""Converts a test data set of format ri-v0.5 into the consignment of FTI010 (FTI beta v1.0) by the eFTI data
element IDs both schemas annotate: an element of the source is written to the element with the same eFTI ID under
the element its parent was written to."""
import sys, glob, lxml.etree as E
XS='{http://www.w3.org/2001/XMLSchema}'
import os
P=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','formats')
NS='urn:eu:move:eFTI:data:standard:'
RAM=NS+'ReusableAggregateBusinessInformationEntity:34'; UDT=NS+'UnqualifiedDataType:34'; QDT=NS+'QualifiedDataType:34'
RSM=NS+'FTI010GetCmdsResponse:1'

# ---------- source model: element declarations with efti id per (type, name, parentId)
ri=E.parse(f'{P}/ri-v0.5/xsd/consignment-common.xsd').getroot()
ri_types={ct.get('name'):ct for ct in ri.findall(XS+'complexType')}
def ri_children(tname):
    ct=ri_types.get(tname)
    return [] if ct is None else list(ct.iter(XS+'element'))
def ri_ann(el, parent_id):
    anns=[a for a in el.iter('efti')]
    m=[a for a in anns if a.get('parentId')==parent_id]
    if len(m)==1: return m[0].get('id')
    if len(anns)==1: return anns[0].get('id')
    return None
def local(t): return t.split(':')[-1] if t else None

# ---------- target model
def load(kind_glob):
    d={}
    for f in glob.glob(kind_glob):
        r=E.parse(f).getroot(); d[r.get('targetNamespace')]=r
    return d
tgt=load(f'{P}/fti-beta-v1.0/xsd/FTI010/*.xsd')
def ttype(ns,name):
    r=tgt[ns]
    for ct in r.findall(XS+'complexType'):
        if ct.get('name')==name: return ct
    return None
PFX={'ram':RAM,'udt':UDT,'qdt':QDT,'rsm':RSM}
def tinfo(el):
    doc={c.tag:(c.text or '').strip() for c in el.iter() if isinstance(c.tag,str) and c.tag.startswith('eFTI_')}
    return doc.get('eFTI_ID')
def tchildren(ns,tname):
    ct=ttype(ns,tname)
    if ct is None: return []
    out=[]
    for e in ct.iter(XS+'element'):
        p,n=e.get('type').split(':')
        out.append((e.get('name'), PFX[p], n, tinfo(e), e.get('maxOccurs','1')))
    return out
def tattrs(ns,tname):
    ct=ttype(ns,tname)
    return [] if ct is None else [(a.get('name'),a.get('use'),a.get('fixed'),tinfo(a)) for a in ct.iter(XS+'attribute')]


# ---------- conversion
def utype(ns,name):
    r=tgt[ns]
    for t in list(r.findall(XS+'complexType'))+list(r.findall(XS+'simpleType')):
        if t.get('name')==name: return t
    return None
ATTR_MAP={'formatId':'format','unitId':'unitCode','currencyId':'currencyID','schemeAgencyId':'schemeAgencyID','schemeId':'schemeID','languageId':'languageID','listAgencyId':'listAgencyID'}
problems=[]; added=[]; dropped=[]
# Attributes FTI beta v1.0 requires that ri-v0.5 does not carry. The values are choices made for the test data.
EQUIPMENT_AGENCY={'RR':'12'}          # rail wagon: UIC
CONTAINER_LIKE={'SW','CN','BX'}       # swap body, container: BIC
# Code values of ri-v0.5 that the code lists of FTI beta v1.0 no longer hold: (parent, element, old) -> new
VALUE_MAP={('UsedLogisticsTransportMeans','TypeCode','31'):'3100'}   # UN/CEFACT Rec. 28: truck, 2-digit -> 4-digit code
_decl={}
def allowed_values(tel,attr):
    a=_decl.get((id(tel),attr))
    return [] if a is None else a
def default_for(attr, tel, sel):
    name=E.QName(tel).localname; parent=E.QName(tel.getparent()).localname
    if attr=='languageID': return 'en'
    if attr=='listAgencyID' and name=='HazardTypeCode': return '6'
    if attr=='schemeAgencyID' and name=='ID':
        if parent=='UsedLogisticsTransportMeans': return 'ZZZ'
        if 'TransportEquipment' not in parent:
            allowed=allowed_values(tel,attr)
            return 'ZZZ' if 'ZZZ' in allowed else (allowed[0] if len(allowed)==1 else None)
        cat=(sel.getparent().findtext('{*}categoryCode') or '').strip()
        if cat in EQUIPMENT_AGENCY: return EQUIPMENT_AGENCY[cat]
        if cat in CONTAINER_LIKE: return '20'
        return '501'
    return None
def set_leaf(tel, tns, tname, sel, path):
    t=utype(tns,tname)
    text=(sel.text or '').strip()
    if t is not None and t.tag==XS+'complexType' and t.find(XS+'simpleContent') is None:
        # element content: a choice of representations (date/time string, indicator string ..)
        opts=[(e.get('name'),e.get('type')) for e in t.iter(XS+'element')]
        names=[o[0] for o in opts]
        if 'DateTimeString' in names:
            c=E.SubElement(tel,'{%s}DateTimeString'%UDT); c.text=text; c.set('format',sel.get('formatId') or '')
        elif 'Indicator' in names:
            c=E.SubElement(tel,'{%s}Indicator'%UDT); c.text=text
        else: problems.append(f'{path}: no known representation among {names}')
        return
    key=(E.QName(tel.getparent()).localname, E.QName(tel).localname, text)
    if key in VALUE_MAP: added.append(f'{path}: {text} -> {VALUE_MAP[key]}'); text=VALUE_MAP[key]
    tel.text=text
    declared={a.get('name'):a for a in (t.iter(XS+'attribute') if t is not None else [])}
    for n,a in declared.items():
        st=utype(tns,a.get('type').split(':')[1]) if a.get('type') else None
        _decl[(id(tel),n)]=[x.get('value') for x in st.iter(XS+'enumeration')] if st is not None else []
    for k,v in sel.attrib.items():
        tk=ATTR_MAP.get(k,k)
        if tk in declared: tel.set(tk,v)
        else: problems.append(f'{path}: attribute {k}={v} has no counterpart (target has {list(declared)})')
    for n,a in declared.items():
        if a.get('use')=='required' and n not in tel.attrib:
            if a.get('fixed'): tel.set(n,a.get('fixed'))
            elif default_for(n, tel, sel) is not None: tel.set(n, default_for(n, tel, sel)); added.append(f'{path}/@{n}={tel.get(n)}')
            else: problems.append(f'{path}: required attribute {n} not in the source')

def convert(sel, stype, sid, tel, ttname, path):
    tch=tchildren(RAM,ttname)
    order={c[0]:i for i,c in enumerate(tch)}
    by_id={}
    for c in tch: by_id.setdefault(c[3],[]).append(c)
    sdecl={e.get('name'):e for e in ri_children(stype)}
    for child in sel:
        if not isinstance(child.tag,str): continue
        name=E.QName(child).localname
        d=sdecl.get(name)
        cid=ri_ann(d,sid) if d is not None else None
        cands=by_id.get(cid,[])
        p=f'{path}/{name}'
        if cid=='eFTI1451':
            dropped.append(f'{p}={child.text}'); continue
        if len(cands)!=1:
            problems.append(f'{p} ({cid}): {"no" if not cands else "ambiguous"} target under {ttname} {[c[0] for c in cands]}')
            continue
        tname,tns,ttn,_,_=cands[0]
        t=E.SubElement(tel,'{%s}%s'%(RAM,tname))
        if tns==RAM and tchildren(RAM,ttn):
            convert(child, local(d.get('type')), cid, t, ttn, p)
        else:
            set_leaf(t,tns,ttn,child,p)
    tel[:]=sorted(tel, key=lambda e: order.get(E.QName(e).localname,999))

def run(src):
    s=E.parse(src).getroot()
    root_el=[e for e in ri.findall(XS+'element') if e.get('name')=='consignment'][0]
    out=E.Element('{%s}SpecifiedSupplyChainConsignment'%RSM, nsmap={'rsm':RSM,None:RAM,'udt':UDT})
    convert(s, local(root_el.get('type')), ROOT_ID, out, 'SupplyChainConsignmentType', '')
    return out
ROOT_ID='ASBIE1027'
if __name__=='__main__' and len(sys.argv)>1:
    problems.clear(); added.clear(); dropped.clear()
    o=run(sys.argv[1])
    print(len(list(o.iter())),'target elements;',len(problems),'problems')
    for p in problems: print('  ',p)
    for p in added: print('   added',p)
    for p in dropped: print('   dropped',p)
    if len(sys.argv)>2: open(sys.argv[2],'wb').write(E.tostring(o,pretty_print=True,xml_declaration=True,encoding='UTF-8'))
