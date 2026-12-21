In the US Quality Core client suites, Inferno simulates a conformant FHIR
server and records the client's requests for quality data through the FHIR
RESTful API. Select the suite that matches the implementation guide (IG) your
client supports.

| Client suite | Data in scope | Implementation guide |
| --- | --- | --- |
| US Quality Core Client v0.5.0 | [USCDI+ Quality V1](https://fhir.org/guides/onc/us-quality-core/en/uscdiquality.html) | [2026 guide](https://fhir.org/guides/onc/us-quality-core/en/) · [CapabilityStatements](https://fhir.org/guides/onc/us-quality-core/en/capability-statements.html) |
| US Quality Core Client v1.0.0-ballot | [USCDI+ Quality Draft V2](https://hl7.org/fhir/us/quality-core/1.0.0-202609-ballot/en/uscdiquality.html) | [Ballot guide](https://hl7.org/fhir/us/quality-core/1.0.0-202609-ballot/en/) · [CapabilityStatements](https://hl7.org/fhir/us/quality-core/1.0.0-202609-ballot/en/capability-statements.html) |

The tests verify that the client can request profile-conformant data from
Inferno using the read and search interactions described in the
CapabilityStatements for the selected IG version.

## Testing Options

During **Client Access**, Inferno displays the FHIR base URL for the selected
suite and generates a unique access token for the run. Send requests to that URL
with the following header.

```text
Authorization: Bearer <Access Token>
```

If the client configuration asks for an access token, enter only the generated
token value shown by Inferno.

### Using Postman

To use Postman as a demonstration client, import the collection for your suite
version. Both collections are in `lib/us_quality_core_test_kit/client/generated/`.
Set the collection's `access_token` to the token from the current Client Access
step before running it.

| Postman collection | Default `base_url` (developer mode) |
| --- | --- |
| [v0.5.0 collection](https://raw.githubusercontent.com/inferno-framework/us-quality-core-test-kit/main/lib/us_quality_core_test_kit/client/generated/v0.5.0/example_client_v050.postman_collection.json) | `http://localhost:4567/custom/us_quality_core_client_v050/fhir` |
| [v1.0.0-ballot collection](https://raw.githubusercontent.com/inferno-framework/us-quality-core-test-kit/main/lib/us_quality_core_test_kit/client/generated/v1.0.0-ballot/example_client_v100_ballot.postman_collection.json) | `http://localhost:4567/custom/us_quality_core_client_v100_ballot/fhir` |

For Docker runs through `http://localhost`, set `base_url` to
`http://localhost/custom/us_quality_core_client_v050/fhir` for v0.5.0 or
`http://localhost/custom/us_quality_core_client_v100_ballot/fhir` for v1.0.0-ballot.
For hosted Inferno runs, use the FHIR base URL displayed during Client Access.

## Test Prerequisites

The client suite requires an Inferno Reference Server containing US Quality Core
example data. In the Docker setup, this reference server is started by
`docker-compose.yml` and loaded from the resources in `client-example-resources/`.
Inferno proxies client requests to the reference server configured by the
`FHIR_REFERENCE_SERVER` environment variable.

Testers may need to pre-register or otherwise identify the target patient in the
client system:

* **Resource ID**: `usqualitycore-patient`
* **Name**: Peter James Chalmers Jr
* **Date of Birth**: 1974-12-25
* **Gender**: male
* **Identifier**: `12345` with system `urn:oid:1.2.36.146.595.217.0.1`

The reference server also contains related clinical data used by the generated
client profile groups. For example, the ballot collection searches for this
patient's CarePlan records with `category=assess-plan`.

## Conformance Criteria

Each client suite evaluates read and search requests for the profiles in its
IG version's USCDI+ Quality mapping. See the
[v0.5.0 general requirements](https://fhir.org/guides/onc/us-quality-core/en/general-requirements.html)
or the [v1.0.0-ballot general requirements](https://hl7.org/fhir/us/quality-core/1.0.0-202609-ballot/en/us-quality-core-general-requirements.html).

The client tests evaluate requests received during the latest Client Access run.
If the client makes requests for a resource type, Inferno evaluates the profile
groups for that resource type. If the client makes no requests for a resource
type, support for that resource type is not evaluated unless required by the
suite logic.

## Test Groups

The client suite is organized into the following high-level group.

### Read & Search

This group contains the client tests. Execution has two phases:

* Inferno waits while the client makes requests to the simulated US Quality Core
  FHIR server.
* Once the tester indicates the client is done, Inferno evaluates the recorded
  requests against the read and search requirements for each profile group.

The Read & Search group includes a Client Access subgroup followed by generated
profile groups. Testers can run the full Read & Search group or run Client
Access followed by selected profile groups to evaluate a smaller set of client
requests.

For example requests for each suite version, see [Using Postman](#using-postman).
