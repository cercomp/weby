require 'rails_helper'

describe Repository do
  it { expect(subject).to belong_to(:site) }
  it { expect(subject).to belong_to(:user).optional }
  it { expect(subject).to have_many(:sites).with_foreign_key('top_banner_id').dependent(:nullify) }
  it { expect(subject).to have_many(:posts_repositories).dependent(:destroy) }
  it { expect(subject).to validate_presence_of(:description) }

  describe '#screen_name' do
    it 'prefers title, then description, then archive_file_name' do
      expect(Repository.new(title: 'Titulo', description: 'Desc', archive_file_name: 'a.png').screen_name).to eq('Titulo')
      expect(Repository.new(description: 'Desc', archive_file_name: 'a.png').screen_name).to eq('Desc')
      expect(Repository.new(archive_file_name: 'a.png').screen_name).to eq('a.png')
    end
  end
end
