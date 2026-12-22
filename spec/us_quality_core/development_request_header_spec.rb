# frozen_string_literal: true

RSpec.describe USQualityCoreTestKit::DevelopmentRequestHeader do
  include_context 'when testing a runnable'

  let(:suite_id) { 'us_quality_core_v050' }
  let(:endpoint) { 'https://fhir.example.test/r4' }
  let(:inputs) do
    {
      url: endpoint,
      patient_ids: 'patient-1',
      smart_auth_info: { access_token: 'sandbox-token' },
      development_request_header: 'X-Test-Tenant: sandbox:one'
    }
  end
  let(:expected_headers) { { 'X-Test-Tenant' => 'sandbox:one', 'Authorization' => 'Bearer sandbox-token' } }
  let(:patient) { { resourceType: 'Patient', id: 'patient-1' } }
  let(:search_test) { find_test(suite, "#{suite_id}_patient__id_search_test") }
  let(:patient_group) { find_test(suite, "#{suite_id}_patient") }
  let(:search_url) { "#{endpoint}/Patient?_id=patient-1" }

  def fhir_response(resource)
    { headers: { 'Content-Type' => 'application/fhir+json' }, body: resource.to_json }
  end

  def bundle(resource: nil, next_url: nil)
    result = { resourceType: 'Bundle', type: 'searchset' }
    result[:entry] = [{ resource: }] if resource
    result[:link] = [{ relation: 'next', url: next_url }] if next_url
    fhir_response(result)
  end

  def results_for(run_result)
    Inferno::Repositories::Results.new.test_run_results_after(test_run_id: run_result.test_run_id, after: Time.at(0))
  end

  def header_warnings(results)
    results.flat_map(&:messages).select { |message| message.type == 'warning' && message.message.include?('custom development header') }
  end

  %w[us_quality_core_v050 us_quality_core_v100_ballot].each do |version|
    context "with #{version}" do
      let(:suite_id) { version }

      it 'sends the header alongside OAuth for GET and POST searches, a next page, and a read in a profile run' do
        page_url = "#{endpoint}/pages/2"
        search = stub_request(:get, search_url).with(headers: expected_headers).to_return(bundle(next_url: page_url))
        page = stub_request(:get, page_url).with(headers: expected_headers).to_return(bundle(resource: patient))
        post = stub_request(:post, "#{endpoint}/Patient/_search").with(headers: expected_headers, body: { _id: 'patient-1' })
        post.to_return(bundle(resource: patient))
        read = stub_request(:get, "#{endpoint}/Patient/patient-1").with(headers: expected_headers).to_return(fhir_response(patient))
        stub_request(:get, "#{search_url}&_revinclude=Provenance:target").to_return(bundle)
        validation = find_test(patient_group, "#{suite_id}_patient_validation_test")
        allow_any_instance_of(validation).to receive(:resource_is_valid?).and_return(true)

        results = results_for(run(patient_group, inputs))
        expect([search, page, post, read]).to all(have_been_requested.once)
        search_result = results.find { |result| result.test_id == search_test.id }
        expect(search_result.result).to eq('pass')
        expect(results.find { |result| result.test_id&.end_with?('_patient_read_test') }.result).to eq('pass')
        expect(header_warnings(results)).to contain_exactly(have_attributes(result_id: search_result.id, message: described_class::WARNING))
      end

      it 'warns once across a full suite and again for a new profile run in the same session' do
        stub_request(:get, %r{\Ahttps://fhir\.example\.test/r4/}).with(headers: expected_headers).to_return(bundle)

        [suite, patient_group].each do |runnable|
          results = results_for(run(runnable, inputs))
          first_search = results.find { |result| result.test_id == search_test.id }
          expect(header_warnings(results)).to contain_exactly(have_attributes(result_id: first_search.id))
        end
      end
    end
  end

  it 'keeps OAuth when the header is omitted or cleared between runs' do
    without_header = stub_request(:get, search_url).with(headers: { 'Authorization' => 'Bearer sandbox-token' }) do |request|
      !request.headers.key?('X-Test-Tenant')
    end.to_return(bundle)
    stub_request(:get, search_url).with(headers: expected_headers).to_return(bundle)
    expect(header_warnings(results_for(run(search_test, inputs.except(:development_request_header))))).to be_empty
    expect(header_warnings(results_for(run(search_test, inputs))).size).to eq(1)
    expect(header_warnings(results_for(run(search_test, inputs.merge(development_request_header: ''))))).to be_empty
    expect(without_header).to have_been_requested.twice
  end

  it 'warns when each run first opens its configured default client, even before a request' do
    first = search_test.new(inputs: inputs.except(:smart_auth_info), scratch: {})
    second = search_test.new(
      inputs: inputs.except(:smart_auth_info).merge(development_request_header: 'X-Test-Tenant: two'),
      scratch: {}
    )
    expect(first.messages + second.messages).to be_empty

    expect(first.fhir_client).to be_instance_of(FHIR::Client)
    expect(first.fhir_client.additional_headers).to eq('X-Test-Tenant' => 'sandbox:one')
    expect(first.messages).to contain_exactly(type: 'warning', message: described_class::WARNING)
    expect(second.messages).to be_empty

    expect(second.fhir_client.additional_headers).to eq('X-Test-Tenant' => 'two')
    expect(second.messages).to eq(first.messages)
    expect(a_request(:any, /.*/)).not_to have_been_made
  end

  it 'surfaces configuration errors during reference reads in both search and reference tests' do
    bad_inputs = inputs.merge(development_request_header: 'missing separator')
    instances = [search_test, find_test(suite, '_medicationrequest_reference_resolution_test')].map do |test|
      test.new(inputs: bad_inputs, scratch: {}, test_session_id: test_session.id)
    end
    reference = FHIR::Reference.new(reference: 'Patient/patient-1')
    expect { instances.first.resolve_reference_value(reference) }.to raise_error(described_class::InvalidInput)
    expect { instances.last.resolve_reference(reference) }.to raise_error(described_class::InvalidInput)
    expect(a_request(:any, /.*/)).not_to have_been_made
  end

  it 'reports malformed or managed headers as an input error before making a request' do
    ['missing separator', 'Bad Name: value', 'X-Test-Tenant: ', "X-Test: first\r\nX-Other: second",
     'aUtHoRiZaTiOn: value', 'CONTENT-type: value', 'Host: value'].each do |input|
      result = run(search_test, inputs.merge(development_request_header: input))
      expect(result.result).to eq('error'), input
      expect(result.result_message).to include('development request header')
      expect(header_warnings(results_for(result))).to be_empty
    end
    expect(a_request(:any, /.*/)).not_to have_been_made
  end

  it 'forwards the header on FHIR page links and redirects, including across origins, after an OAuth refresh' do
    token_url = 'https://auth.example.test/token'
    auth = { access_token: 'old', refresh_token: 'refresh', token_url:, auth_type: 'public' }
    token = stub_request(:post, token_url).with { |request| !request.headers.key?('X-Test-Tenant') }
    token.to_return(headers: { 'Content-Type' => 'application/json' }, body: { access_token: 'sandbox-token', expires_in: 3600 }.to_json)
    other_port = 'https://fhir.example.test:8443/pages/2'
    off_server = 'https://pages.example.test/last'
    development_header = { 'X-Test-Tenant' => 'sandbox:one' }
    search = stub_request(:get, search_url).with(headers: expected_headers).to_return(bundle(next_url: other_port))
    other_page = stub_request(:get, other_port).with(headers: development_header)
    other_page.to_return(bundle(next_url: "#{endpoint}/pages/3"))
    redirect = stub_request(:get, "#{endpoint}/pages/3").with(headers: expected_headers)
    redirect.to_return(status: 302, headers: { 'Location' => '/r4/pages/4' })
    same_server = stub_request(:get, "#{endpoint}/pages/4").with(headers: expected_headers)
    same_server.to_return(status: 302, headers: { 'Location' => off_server })
    last_page = stub_request(:get, off_server).with(headers: development_header)
    last_page.to_return(bundle)

    result = run(search_test, inputs.merge(smart_auth_info: auth))
    expect(result.result).to eq('skip') # The final bundle is empty.
    expect([token, search, other_page, redirect, same_server, last_page]).to all(have_been_requested.once)
    results = results_for(result)
    expect(header_warnings(results).size).to eq(1)
    recorded = results.flat_map(&:requests).to_h do |request|
      details = Inferno::Repositories::Requests.new.find_full_request(request.id)
      [details.url, details.request_header('X-Test-Tenant')&.value]
    end
    expect(recorded).to include(search_url => 'sandbox:one', token_url => nil, other_port => 'sandbox:one', off_server => 'sandbox:one')
  end

  it 'adds the header to FHIR reads and omits it on separately fetched external references' do
    test = find_test(suite, '_medicationrequest_reference_resolution_test')
    resolver = test.new(inputs: inputs.except(:smart_auth_info), scratch: {}, test_session_id: test_session.id)
    other_url = 'https://external.example.test/r4/Patient/patient-1'
    stub_request(:get, other_url).with { |request| !request.headers.key?('X-Test-Tenant') }.to_return(fhir_response(patient))
    stub_request(:get, "#{endpoint}/Patient/patient-1").with(headers: { 'X-Test-Tenant' => 'sandbox:one' }).to_return(fhir_response(patient))

    expect(resolver.resolve_reference(FHIR::Reference.new(reference: other_url)).id).to eq('patient-1')
    ["#{endpoint}/Patient/patient-1", 'Patient/patient-1'].each do |reference|
      expect(resolver.resolve_reference(FHIR::Reference.new(reference:)).id).to eq('patient-1')
    end
    expect(resolver.messages).to contain_exactly(type: 'warning', message: described_class::WARNING)
  end
end
