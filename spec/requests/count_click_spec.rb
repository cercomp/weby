# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'POST /count/:model/:id', type: :request do
  let!(:site) { create(:site, name: 'portal-clicks') }
  let(:host_name) { "#{site.name}.localhost" }

  it 'increments click_count for whitelisted banner model and returns 200' do
    expect(Sticker::Banner).to receive(:increment_counter).with(:click_count, '42')

    post '/count/banner/42', headers: { 'HOST' => host_name }

    expect(response).to have_http_status(:ok)
  end

  it 'rejects non-whitelisted model names with 400 without instantiating arbitrary classes' do
    expect(User).not_to receive(:increment_counter)
    expect(Site).not_to receive(:increment_counter)

    %w[user site kernel invalid_model].each do |model_name|
      post "/count/#{model_name}/1", headers: { 'HOST' => host_name }
      expect(response).to have_http_status(:bad_request)
    end
  end

  it 'rejects non-numeric IDs with 400' do
    expect(Sticker::Banner).not_to receive(:increment_counter)

    post '/count/banner/abc', headers: { 'HOST' => host_name }

    expect(response).to have_http_status(:bad_request)
  end
end
