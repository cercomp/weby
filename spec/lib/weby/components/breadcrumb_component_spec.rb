require 'rails_helper'

describe BreadcrumbComponent do
  it { should have_setting :label }

  it { should have_i18n_setting :label }

  it 'guards against cyclic parent_id chains in the view template' do
    template = File.read(Rails.root.join('lib/weby/components/breadcrumb/views/_show.html.erb'))
    expect(template).to include('visited = Set.new')
    expect(template).to include('visited.include?(item.parent_id)')
    expect(template).to include('arr.size >= 50')
  end
end
