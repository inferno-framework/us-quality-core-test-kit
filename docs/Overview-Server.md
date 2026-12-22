The US Quality Core server tests simulate a client retrieving quality data
through the FHIR RESTful API. In Inferno, select the suite that matches the
implementation guide (IG) your server supports.

| Server suite | Data in scope | Implementation guide |
| --- | --- | --- |
| US Quality Core Server v0.5.0 | USCDI+ Quality V1 | [2026 guide](https://fhir.org/guides/onc/us-quality-core/en/) · [Server CapabilityStatement](https://fhir.org/guides/onc/us-quality-core/en/CapabilityStatement-us-quality-core-server.html) |
| US Quality Core Server v1.0.0-ballot | USCDI+ Quality Draft V2 | [Ballot guide](https://hl7.org/fhir/us/quality-core/1.0.0-202609-ballot/en/) · [Server CapabilityStatement](https://hl7.org/fhir/us/quality-core/1.0.0-202609-ballot/en/CapabilityStatement-us-quality-core-server.html) |

The tests check support for profiles with USCDI+ Quality-flagged elements and
inherited US Core MustSupport elements. They also verify the `read` and
`search-type` interactions, search parameters, and parameter combinations
required by the selected Server CapabilityStatement.

Other Inferno test kits can reuse these tests. This guide describes how to run
the server suite outside the context of another implementation guide or
certification criterion.

## Testing Options

Provide the following inputs for the server under test.

* The FHIR endpoint URL for the server under test.
* Optional OAuth credentials if the endpoint requires authorization.
* An optional **Development request header** for sandbox testing.
* One or more patient IDs whose records demonstrate the in-scope data elements
  for the selected IG version.
* For the v1.0.0-ballot CarePlan search tests, the **CarePlan Category Code**
  for the records you want to retrieve. The **Inferno Reference Server** preset
  sets the **CarePlan Category Code** input to `assess-plan`.

### Using a Development Request Header

Both server suites accept one header in the form `Header-Name: value`, such
as `X-Test-Tenant: sandbox`. Use **OAuth Credentials** for authorization.

**Do not include any sensitive information.** Inferno includes the header in
FHIR reads and searches, records its value in the request details, and may
forward it to other servers when following page links or redirects.

With the header configured, Inferno shows one warning per run when a test
first opens the FHIR client. For production testing, clear the
**Development request header** field and rerun the tests to verify that the
server works without the header.

## Test Prerequisites

Servers do not need to load a fixed data set to run these tests. However, the
server under test must expose representative data for the supplied patient IDs.
Choose records that exercise the profile elements and searches required by the
selected IG version.

The repository includes a Docker-based Inferno Reference Server loaded from
`client-example-resources/` for local client testing and development. That
reference server can also be useful as a known data source while developing or
debugging the server tests.

## Conformance Criteria

Each server suite focuses on the profiles and elements in scope for its
USCDI+ Quality data set, including QI-Core-derived profiles within that scope.
See the [v0.5.0 general requirements](https://fhir.org/guides/onc/us-quality-core/en/general-requirements.html)
or the [v1.0.0-ballot general requirements](https://hl7.org/fhir/us/quality-core/1.0.0-202609-ballot/en/us-quality-core-general-requirements.html).

Testers may run the entire suite or selected profile groups. A selected group
passes when the server demonstrates the required API behavior and returns
resources that satisfy the relevant profile, terminology, reference, and element
requirements.

## Test Groups

The server suite is organized under one high-level group.

### US Quality Core FHIR API

This group contains the server tests for the US Quality Core FHIR API. The
tests are principally organized by profile or resource type and include:

* Search tests for required search parameters and required search parameter
  combinations.
* Read tests for resources discovered during search.
* Provenance `_revinclude` search tests where applicable.
* Profile validation using the HL7 FHIR Validator and the US Quality Core IG
  package.
* Checks for USCDI+ Quality-flagged elements, inherited US Core MustSupport
  elements, terminology bindings, and mandatory elements.
* Reference resolution checks for supported references.

Users may provide a single patient ID or a comma-separated list of patient IDs.
Providing multiple patient IDs can help the tests evaluate required elements
across a broader set of resources.

Some profile groups depend on resources discovered through references from other
groups. When possible, run the full US Quality Core FHIR API group rather than
isolating non-patient-scoped groups.
