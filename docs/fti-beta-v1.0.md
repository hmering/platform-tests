# Message format FTI beta v1.0

This fork adds the message format **FTI beta v1.0** (`formats/fti-beta-v1.0`) next to the format of the eFTI
reference implementation (`formats/ri-v0.5`), which stays unchanged. FTI beta v1.0 is the latest schema version
published by DG MOVE and the one the [eFTI4ALL TestBed](https://github.com/digilogistika/efti-testbed) recommends for
integrations, so a platform that follows that recommendation can prepare with the same test suite.

The final eFTI XML schema is not published yet. This format is a bridge until then: it lets platforms test today
against what the TestBed accepts today, and it will be replaced by a sibling folder once the final schema exists.

- [Status](#status)
- [Running the suite with this format](#running-the-suite-with-this-format)
- [Why a second format](#why-a-second-format)
- [What is in the format folder](#what-is-in-the-format-folder)
- [How the messages map](#how-the-messages-map)
- [Decisions taken for this format](#decisions-taken-for-this-format)
- [Test data](#test-data)
- [Known gaps of the schema](#known-gaps-of-the-schema)
- [What changed in the code](#what-changed-in-the-code)
- [Checking the format files](#checking-the-format-files)
- [Open questions](#open-questions)

## Status

The test runner runs this format end to end. In the CI of this fork, the full scenario (all 8 data sets, lifecycle,
negative cases and per-message checks) passes against the pseudo-platform over real AS4, for both formats.

| Part | State |
|---|---|
| Schemas (`xsd/`) | Copied unchanged from the TestBed repository. |
| Message templates, test data, format descriptor, rules, pseudo-platform helpers | Done. Covered by `FormatContractTest`, which checks every format folder. |
| Java code (`core`, `runner`, `pseudo-platform`) | Supports both formats; `ri-v0.5` behaves as before. |
| Unit tests (`./mvnw verify`) | Pass. |
| End-to-end run against the pseudo-platform | Passes for `ri-v0.5` and `fti-beta-v1.0` (CI job `end-to-end`, one run per format). |
| Run against a real platform or the TestBed | **Not done yet.** The [open questions](#open-questions) decide whether a real platform passes. |

A pass against the pseudo-platform shows that the suite and the format are consistent with each other. It does not
show that the format matches what the TestBed sends and accepts in every detail; that needs a run with a platform
that is connected to the TestBed.

## Running the suite with this format

The built-in pseudo-platform and the runner take the format from the environment variable `TST_FORMAT`
(default `ri-v0.5`):

```sh
cd deploy
TST_FORMAT=fti-beta-v1.0 sh tst.sh start     # the pseudo-platform is created with the format
TST_FORMAT=fti-beta-v1.0 sh tst.sh run       # the runner uses the same format
TST_FORMAT=fti-beta-v1.0 python3 run-all.py  # or: all data sets without an operator
```

Set the variable for both commands. To switch the format of a running setup, stop it first (`sh tst.sh stop`).

For your own platform, set the format in its runner configuration `deploy/platforms/<partyId>/tst.yml`
(created by `sh tst.sh onboard`, see [GETTING_STARTED.md](../GETTING_STARTED.md)) and leave `TST_FORMAT` unset:

```yaml
formatDir: /app/formats/fti-beta-v1.0
```

Your platform then exchanges FTI004, FTI009, FTI010, FTI025, FTI029 and FTI030 with the runner over eDelivery.
Example messages are in `formats/fti-beta-v1.0/templates/`, the test data sets for a direct import in
`formats/fti-beta-v1.0/testdata/`. Two things differ from the TestBed: the runner speaks eDelivery only (the
TestBed also offers a REST API), and it sends the complete FTI004 to FTI030 messages.

## Why a second format

| | `ri-v0.5` | `fti-beta-v1.0` |
|---|---|---|
| Origin | Schema of the eFTI4EU reference implementation | Schemas FTI004 to FTI030 published by DG MOVE (beta) |
| eFTI4ALL TestBed | Supported | Supported and recommended |
| Estonian national gate (`kemit-ee/efti-gate-ee`) | not checked | Implemented (`code/xml-mapper`) |
| Message header | Request ID as attribute | Message instance ID, time stamp, type code, status code, end-to-end transaction ID |
| UIL in the message | In requests only | In every message |

A platform can speak only one format on a connection. A test tool that knows only the older one cannot be used by
a platform built on the newer one. Supporting the current and the previous version side by side (N and N-1) is what
the TestBed does, and what this fork adds to the test suite.

## What is in the format folder

| Path | Content |
|---|---|
| `xsd/FTI004`, `FTI009`, `FTI010`, `FTI025`, `FTI029`, `FTI030` | The six messages exchanged between a gate and a platform. FTI019 and FTI021 (identifier search between gates) are not part of the platform interface and are left out. |
| `xsd/eFTIXM-SubMap` | The full data model with the subset annotations, which the schema of FTI010 does not carry. |
| `format.properties` | Root element and schema per message kind, XPaths of all fields, status codes, identifier definitions, limitations. |
| `templates/*.xml` | The 14 messages the runner and the pseudo-platform send, with the same names as in `ri-v0.5`. |
| `schematron/messages.sch` | Rules on single messages, each tagged with its test case ID. |
| `testdata/*.xml` | The 8 test data sets as the data set of a data response (FTI010). |
| `platform/identifiers.xsl` | Derives the identifier set of an upload (FTI004) from a data set. |
| `platform/consignee-signature.xsl` | Sets the actual delivery date at the consignee signature. |

## How the messages map

| Message kind | `ri-v0.5` | `fti-beta-v1.0` | Direction |
|---|---|---|---|
| Identifier upload | `saveIdentifiersRequest` | FTI004 `FTI004UploadIdentifierRequest` | platform to gate |
| Upload status | `saveIdentifiersResponse` | FTI029 `FTI029UploadIdentifierResponse` | gate to platform |
| Data request | `uilQuery` | FTI009 `FTI009GetCmdsRequest` | gate to platform |
| Data response | `uilResponse` | FTI010 `FTI010GetCmdsResponse` | platform to gate |
| Follow-up | `postFollowUpRequest` | FTI025 `FTI025LodgeFollowUpCommRequest` | gate to platform |
| Follow-up acknowledgement | `postFollowUpResponse` | FTI030 `FTI030LodgeFollowUpCommResponse` | platform to gate |

| Field | `ri-v0.5` | `fti-beta-v1.0` |
|---|---|---|
| Request ID | `@requestId` | `ExchangedDocument/RequestedSpecifiedQuery/ID` (eFTI1794, end-to-end transaction ID); of a follow-up: `ExchangedDocument/ID` (eFTI1) |
| Message instance ID | not carried | `ExchangedDocument/ID` (eFTI1) |
| Time stamp | not carried | `ExchangedDocument/IssueDateTime` (eFTI4), format 207 only |
| Referenced request of a follow-up | `@uilQueryRequestId` | `ExchangedDocument/RequestedSpecifiedQuery/ID` of the follow-up (eFTI1794) |
| Gate, platform and data set ID | `uil/*` in requests, `@datasetId` in uploads | `EFTIIDInformation/UniqueIDSetUniqueIDSet/*` in every message |
| Status | `@status`, `200` is success | `ExchangedDocument/StatusCode` (eFTI1755): `C` completed, `E` error, `P` pending, `T` terminated, `U` unauthorized |
| Error description | `description` | `ExchangedDocument/IncludedNote/Content` (eFTI8), with `ContentCode` (eFTI2014) |
| Subsets of a request | `subsetId` | `MessageInformation/SubsetID`, also mandatory in the data response |
| Data set | `consignment` in namespace `http://efti.eu/v1/consignment/common` | `SpecifiedSupplyChainConsignment` of FTI010 |
| Identifier set | `consignment` in namespace `http://efti.eu/v1/consignment/identifier` | `ParameterIDSetCriteria` of FTI004 |
| Follow-up text | `message` | `MessageInformation/FollowUp` (eFTI2018), attachments possible |

## Decisions taken for this format

Where the schema leaves a choice, the format follows what the TestBed and the Estonian national gate
([kemit-ee/efti-gate-ee](https://github.com/kemit-ee/efti-gate-ee), `code/xml-mapper/src/efti/xml/fti/`) do, as
both are built by the same developers and platforms test against them. Each decision is one line in
`format.properties` and can be changed there.

1. **Error responses carry status `E` and an HTTP status code as content code.** `400` for a request rejected as
   invalid, `404` for an unknown data set. The schema does not restrict the content code.
2. **A follow-up carries the transaction ID of the data request it refers to, and FTI030 echoes it.** This is the
   rule of the technical guidance the test suite checks in T-RUN-05 (the acknowledgement echoes the request ID of
   the data request, not the follow-up's own). In this format the transaction ID is eFTI1794, so the follow-up
   carries it in `RequestedSpecifiedQuery/ID`, and its own ID is its message instance ID (eFTI1). The referenced
   message instance ID (eFTI1906), which is optional, is not sent. The Estonian gate does it differently: it gives a
   follow-up a transaction ID of its own and lists the referenced IDs in eFTI1906. A platform that simply echoes
   eFTI1794 works with both; see [open questions](#open-questions).
3. **The request ID of a message is its end-to-end transaction ID (eFTI1794)**, not its message instance ID
   (eFTI1). A response carries a new message instance ID and the transaction ID of the request.
4. **A data set holds dangerous goods if it describes any** (`ApplicableTransportDangerousGoods` anywhere in it).
   The data set of this format has no dangerous goods indicator; an upload states dangerous goods with an
   indication code (CL-058).
5. **The requester country of the runner's requests is `EE`** (`request.requesterCountry`). The element is
   mandatory in FTI009 and FTI025.
6. **A required element of the schema counts as mandatory, any other as conditional** in every subset it belongs
   to, because the schema states no status per subset.

## Test data

The 8 data sets are generated from those of `ri-v0.5` by `tools/fti-beta/convert_testdata.py`. The script maps
by the eFTI data element IDs that both schemas annotate: an element is written to the element with the same eFTI
ID under the element its parent was written to. No element had to be mapped by hand. The operator's values in
`testdata/*.md` therefore apply to both formats, with these differences:

| Difference | `ri-v0.5` | `fti-beta-v1.0` | Applies to |
|---|---|---|---|
| Dangerous goods indicator (eFTI1451) | `true` or `false` | not carried | all data sets |
| Type code of the transport means | `31` | `3100` (4-digit code of UN/CEFACT Rec. 28; the code list no longer holds 2-digit codes) | DS1C |
| Scheme agency of the transport means ID (`schemeAgencyID`, mandatory) | not carried | `ZZZ` | all data sets |
| Scheme agency of a transport equipment ID (mandatory) | not carried | `12` rail wagon, `20` swap body or container, `501` otherwise | data sets with equipment |
| Scheme agency of the ID of the certifying party (mandatory) | not carried | `87`, the only value the schema allows there | DS4 |
| Language of a text (`languageID`, mandatory) | not carried | `en` | all texts |
| Agency of the hazard class code (`listAgencyID`, mandatory) | not carried | `6` | DS2-DG |

The values in the right column other than `3100` are attributes this format requires and `ri-v0.5` does not carry.
They are choices made for the test data; see [open questions](#open-questions).

The identifier set of an upload is derived from the data set by `platform/identifiers.xsl`. When the data set
holds dangerous goods, it writes the indication code `2`, which fits the dangerous goods of the test data
(UN 1263, packing group II); the code cannot be derived from the data set.

## Known gaps of the schema

These are properties of FTI beta v1.0, not of this test suite. The test report states them as a note on the test
case concerned (`limitation.*` in `format.properties`).

- **One list per field in the identifier upload.** For two trailers uploaded as IDs `[A, B]` and registration
  countries `[DE, PL]`, which country belongs to which trailer is not recorded. The suite pairs the values by
  position and checks that the lists are equally long, but a platform that mixes them up sends a valid upload
  (T-DAT-03). Equipment without a value for a field cannot be represented, as a list has no empty entry.
- **No status per subset.** The schema does not say whether an element is mandatory, conditional or optional in a
  subset (T-DAT-04).
- **Subset IDs are an enumeration.** A data request with an unknown subset ID is schema-invalid, so T-NEG-05
  cannot be told apart from T-NEG-02.
- **The message type code is not tied to the message.** The schema of FTI010 accepts any type code; a Schematron
  rule checks it.
- **The actual delivery date is a date without time.** The schema of FTI010 allows only format 102 (CCYYMMDD) for
  eFTI188, while the carrier acceptance date may carry a time (format 205). The pseudo-platform therefore records the
  day of the consignee signature only.
- **Code lists are not settled.** The meaning of some codes (for example scheme agencies `501` to `503`) is not
  part of the schema files.

## What changed in the code

The README of the original repository expects a new format to need only a sibling folder. FTI beta v1.0 differs
in structure, so the code changed as listed below. `ri-v0.5` behaves as before: every new key of
`format.properties` is optional and falls back to the previous behaviour.

| Module | Change | Keys of `format.properties` |
|---|---|---|
| `core` (`Format`) | A message is validated against the schema of its kind. The message schemas of this format cannot be loaded into one schema set: each brings its own cut-down definition of the shared namespaces. | `validation.xsd.<KIND>` |
| `core` (`Format`) | Templates may use a message instance ID, a payload time stamp and a requester country without the caller providing them. | placeholders `messageId`, `issueDateTime`, `requesterCountry`; `request.requesterCountry` |
| `core` (`SubsetSchema`) | A second loader reads subset annotations from `xsd:documentation` (subset IDs without status), with types in imported namespaces and `xsd:choice`. The annotations come from the subset map of the full data model and are applied to the data set of FTI010. | `annotation.style`, `annotation.subsetId`, `dataset.subsets.xsd`, `dataset.subsets.element` |
| `core` (`Format`) | The identifier set is derived by a stylesheet, and which identifiers a response restricted to subsets must return follows from the data set elements they are read from. | `identifiers.derivation`, `identifier.<TYPE>.elements` |
| `core` (`Format`, `FormatContractTest`) | A format may declare that the unknown-subset fault is schema-invalid and that only consignments with dangerous goods state so. | `fault.unknownSubset.schemaValid`, `identifier.DANGEROUS_GOODS.alwaysStated` |
| `pseudo-platform` | Responses carry the UIL with the platform's own identifiers and the known subsets of the request; uploads carry the UIL; a response gets a request ID of its own if there is none to echo and the format requires one. | none |
| `runner` | The upload status repeats the UIL. The foreign platform identifier of T-NEG-04 and T-NEG-08 was shortened to 17 characters (`TEST-FOREIGN-PF`), the maximum this format allows, so that the probe stays schema-valid. | none |
| `runner`, `deploy/`, CI | `TST_FORMAT` selects the format of the pseudo-platform and the runner; the CI runs the end-to-end job once per format. | none |

Not changed: the runner does not read the message instance ID (eFTI1) and the payload time stamp (eFTI4) yet, so
T-ALL-03 still checks the uniqueness of the AS4 message IDs, as in `ri-v0.5`. The gate and platform identifiers of
responses, which `ri-v0.5` does not carry, are checked in this format (T-DAT-02, T-NEG-04, T-NEG-08).

Compared with `ri-v0.5`, a few elements belong to other subsets in the subset map of this format. For example the
mode of transport is not part of EU01, so a response restricted to EU01 does not return it.

## Checking the format files

`FormatContractTest` checks every format folder with the Java code. The files of this format can also be checked
without it:

```sh
pip install lxml elementpath
python3 tools/fti-beta/check_format.py
```

The script checks that

1. every message template, filled with sample values, is valid against the schema of its message, and the
   fault-injection templates that are meant to be schema-invalid are;
2. every test data set is valid as the data set of a data response (FTI010);
3. the identifier set derived from every test data set is a valid identifier upload (FTI004);
4. the identifier expressions of `format.properties` give the same values on a data set and on its identifier set,
   which is what T-DAT-05 compares;
5. every test data set holds exactly the values of its counterpart in `formats/ri-v0.5`, apart from the documented
   differences.

It does not run the Schematron rules or `consignee-signature.xsl`; the Java tests and the end-to-end run do.

To regenerate a test data set from its `ri-v0.5` counterpart:

```sh
python3 tools/fti-beta/convert_testdata.py formats/ri-v0.5/testdata/ds1-road.xml formats/fti-beta-v1.0/testdata/ds1-road.xml
```

The script prints what it added, recoded and left out. Restore the header comment of the file afterwards.

## Open questions

These need an answer from the TestBed developers or DG MOVE before results in this format are relied on.

1. Which scheme agency codes (CL-029) apply to a road vehicle registration and to a trailer? The test data use
   `ZZZ` and `501`.
2. Does the TestBed answer an error with status `E` and an HTTP status code as content code, as the Estonian
   gate does?
3. Which transaction ID (eFTI1794) does the TestBed put into a follow-up: that of the data request it refers
   to, as this format does, or a new one with the referenced IDs in eFTI1906, as the Estonian gate does? A
   platform that rejects follow-ups with an unknown transaction ID behaves differently in the two cases.
4. Does the TestBed accept a complete FTI004 from a platform over eDelivery, or only `ParameterIDSetCriteria`
   over the REST API? The templates of this format send the complete message.
5. Which dangerous goods indication code (CL-058) fits each dangerous goods data set? The pseudo-platform
   sends `2`.
6. The schema of FTI025 limits the text of a follow-up to 512 characters and allows attachments. Should
   T-RUN-05 (b), which `ri-v0.5` reports as not applicable, send an attachment in this format?
