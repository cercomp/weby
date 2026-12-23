require 'weby/diff_highlighter'

RSpec.describe Weby::DiffHighlighter do
  describe '.summary_pair' do
    it 'retorna os valores originais quando ambos sao curtos' do
      before_s, after_s = described_class.summary_pair('Rascunho', 'Publicado')
      expect(before_s).to eq('Rascunho')
      expect(after_s).to eq('Publicado')
    end

    it 'extrai apenas o trecho alterado de um HTML longo quando apenas o link PDF muda' do
      before_html = '<p>O Conselho de Ensino, Pesquisa e Extensão (Cepec) aprovou, em reunião realizada na sexta-feira, 2 de outubro de 2026, os <a href="https://files.cercomp.ufg.br/weby/up/84/o/Calendário_-_2026_2_-_Cerimônias.pdf" target="_blank" rel="noopener">calendários de colações de grau das turmas de 2026/2</a>.</p>'
      after_html = '<p>O Conselho de Ensino, Pesquisa e Extensão (Cepec) aprovou, em reunião realizada na sexta-feira, 2 de outubro de 2026, os <a href="https://files.cercomp.ufg.br/weby/up/84/o/Calend%C3%A1rio_de_Cola%C3%A7%C3%B5es_de_Grau_-_2026_2_atualizado_23.12.pdf" target="_blank" rel="noopener">calendários de colações de grau das turmas de 2026/2</a>.</p>'

      before_s, after_s = described_class.summary_pair(before_html, after_html)

      expect(before_s).to eq('…Calendário_-_2026_2_-_Cerimônias.pdf…')
      expect(after_s).to eq('…Calend%C3%A1rio_de_Cola%C3%A7%C3%B5es_de_Grau_-_2026_2_atualizado_23.12.pdf…')
      expect(before_s).not_to include('Cepec')
      expect(after_s).not_to include('Cepec')
    end

    it 'trata valores nulos ou vazios sem erro' do
      expect(described_class.summary_pair(nil, 'Novo texto')).to eq(['', 'Novo texto'])
      expect(described_class.summary_pair('Texto antigo', nil)).to eq(['Texto antigo', ''])
    end
  end

  describe '.compute' do
    it 'indica identical: true quando os textos sao iguais' do
      diff = described_class.compute('mesmo texto', 'mesmo texto')
      expect(diff[:identical]).to be(true)
    end

    it 'captura contexto antes e depois da alteracao para exibicao detalhada' do
      before_html = '<p>Introducao longa da noticia aqui para testar contexto. Data: 10/10/2026. Encerramento longo da noticia.</p>'
      after_html = '<p>Introducao longa da noticia aqui para testar contexto. Data: 23/12/2026. Encerramento longo da noticia.</p>'

      diff = described_class.compute(before_html, after_html, context: 10)

      expect(diff[:identical]).to be(false)
      expect(diff[:changed_before]).to eq('10/10/2026.')
      expect(diff[:changed_after]).to eq('23/12/2026.')
      expect(diff[:prefix_context]).to include('Data: ')
      expect(diff[:truncated_before]).to be(true)
      expect(diff[:truncated_after]).to be(true)
    end
  end
end
