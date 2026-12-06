# frozen_string_literal: true

require 'rails_helper'

RSpec.describe OmniauthCallbacksController, type: :controller do
  before do
    @request.env['devise.mapping'] = Devise.mappings[:user]
  end

  describe '#shibboleth (DT-06)' do
    it 'provisions new federated accounts with high-entropy random passwords (>= 32 hex chars)' do
      auth_hash = {
        mail: 'federado@ufg.br',
        name: 'Joao',
        last_name: 'Ferreira'
      }
      allow(controller).to receive(:get_vars).and_return(auth_hash)
      allow(Weby::Settings::Cafe).to receive(:login_host).and_return('https://login.ufg.br')

      captured_password = nil
      allow(User).to receive(:new).and_wrap_original do |original, *args|
        captured_password = args.first[:password]
        original.call(*args)
      end

      expect { get :shibboleth }.to change(User, :count).by(1)

      expect(captured_password).to match(/\AA[0-9a-f]{64}\z/)
      expect(captured_password.length).to be >= 33
    end
  end
end
