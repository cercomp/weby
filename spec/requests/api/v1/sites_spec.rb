require 'swagger_helper'

RSpec.describe 'api/v1/sites', type: :request do
  let(:locale) { FactoryBot.create(:locale) }
  let(:user) { FactoryBot.create(:user) }
  let(:site_record) { FactoryBot.create(:site, locales: [locale]) }
  let(:id) { site_record.id }
  let(:search) { site_record.name }
  let(:site_post) do
    {
      managers: [user.id],
      theme: 'weby',
      site: {
        name: "site#{rand(1000..9999)}",
        title: 'New Site',
        locale_ids: [locale.id]
      }
    }
  end
  let(:site_put) do
    {
      site_id: site_record.id,
      managers: [user.id],
      theme: 'weby',
      site: {
        title: 'Updated Site'
      }
    }
  end

  path '/api/v1/sites' do

    get('Lista de sites') do
      parameter name: :search, in: :query, type: :string, description: 'Nome do site'
      response(200, 'successful') do

        after do |example|
          example.metadata[:response][:content] = {
            'application/json' => {
              example: JSON.parse(response.body, symbolize_names: true)
            }
          }
        end
        run_test!
      end
    end

    post('Cria site') do
      consumes 'application/json'
      parameter name: :site, in: :body, schema: {
        type: :object,
        properties: {
          managers: { type: :array, items: {type: :integer}, description: 'IDs dos gerenciadores do site' },
          theme: { type: :string, description: 'Nome do tema' },
          site: {
            type: :object,
            properties: {
              name: { type: :string, description: 'Nome do site' },
              title: { type: :string, description: 'Título do site' },
              locale_id: { type: :array, items: {type: :integer}, description: 'ID do idioma do site' },
              parent_id: { type: :integer, description: 'ID do site pai' },
            }
          }
        },
        required: [ 'managers', 'theme' ]
      }
      response(200, 'successful') do
        let(:site) { site_post }

        after do |example|
          example.metadata[:response][:content] = {
            'application/json' => {
              example: JSON.parse(response.body, symbolize_names: true)
            }
          }
        end
        run_test!
      end
    end
  end

  path '/api/v1/sites/{id}' do
    parameter name: 'id', in: :path, type: :string, description: 'id'

    get('show site') do
      response(200, 'successful') do

        after do |example|
          example.metadata[:response][:content] = {
            'application/json' => {
              example: JSON.parse(response.body, symbolize_names: true)
            }
          }
        end
        run_test!
      end
    end

    patch('update site') do
      consumes 'application/json'
      parameter name: :site, in: :body, schema: {
        type: :object,
        properties: {
          site_id: { type: :integer, description: 'ID do site' },
          managers: { type: :array, items: {type: :integer},  description: 'IDs dos gerenciadores do site' },
          theme: { type: :string, description: 'Nome do tema' }
        },
        required: [ 'managers', 'theme' ]
      }
      response(200, 'successful') do
        let(:site) { site_put }

        after do |example|
          example.metadata[:response][:content] = {
            'application/json' => {
              example: JSON.parse(response.body, symbolize_names: true)
            }
          }
        end
        run_test!
      end
    end

    put('Atualiza site') do
      consumes 'application/json'
      parameter name: :site, in: :body, schema: {
        type: :object,
        properties: {
          site_id: { type: :integer, description: 'ID do site' },
          managers: { type: :array, items: {type: :integer},  description: 'IDs dos gerenciadores do site' },
          theme: { type: :string, description: 'Nome do tema' }
        },
        required: [ 'managers', 'theme' ]
      }
      response(200, 'successful') do
        let(:site) { site_put }

        after do |example|
          example.metadata[:response][:content] = {
            'application/json' => {
              example: JSON.parse(response.body, symbolize_names: true)
            }
          }
        end
        run_test!
      end
    end

    delete('deleta site') do
      response(200, 'successful') do

        after do |example|
          example.metadata[:response][:content] = {
            'application/json' => {
              example: JSON.parse(response.body, symbolize_names: true)
            }
          }
        end
        run_test!
      end
    end
  end

  describe 'PATCH /api/v1/sites/:id atomic update (DT-04)' do
    let!(:api_app) { App.create!(name: 'API Consumer', code: 'api-consumer-dt04') }
    let!(:manager_a) { FactoryBot.create(:user) }
    let!(:manager_b) { FactoryBot.create(:user) }
    let!(:target_site) do
      s = FactoryBot.create(:site, locales: [locale])
      admin_role = s.find_or_create_local_admin_role!
      manager_a.roles << admin_role
      s
    end
    let(:auth_headers) do
      {
        'weby-app-code' => api_app.code,
        'weby-api-token' => api_app.api_token
      }
    end

    it 'rolls back local_admin removal when site attributes fail validation' do
      patch "/api/v1/sites/#{target_site.id}",
            params: { managers: [manager_b.id], site: { name: '' } },
            headers: auth_headers

      expect(response).to have_http_status(:forbidden)
      expect(target_site.reload.roles.local_admin.joins(:users).pluck('users.id')).to eq([manager_a.id])
    end

    it 'rolls back and preserves previous local_admin when managers list is invalid' do
      patch "/api/v1/sites/#{target_site.id}",
            params: { managers: [-999_999], site: { title: 'Should Not Persist' } },
            headers: auth_headers

      expect(response).to have_http_status(:forbidden)
      expect(target_site.reload.title).not_to eq('Should Not Persist')
      expect(target_site.roles.local_admin.joins(:users).pluck('users.id')).to eq([manager_a.id])
    end

    it 'updates site and replaces managers atomically using existing app auth' do
      patch "/api/v1/sites/#{target_site.id}",
            params: { managers: [manager_b.id], site: { title: 'Updated Atomically' } },
            headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(target_site.reload.title).to eq('Updated Atomically')
      expect(target_site.roles.local_admin.joins(:users).pluck('users.id')).to eq([manager_b.id])
    end
  end
end
