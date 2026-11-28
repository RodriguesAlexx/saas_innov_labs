-- Dados de demonstração (opcional)
use controle_de_inventario;

insert into Categoria (tipo) values ('Papelaria'), ('Informática'), ('Limpeza'), ('Copa e Cozinha');

insert into Fornecedor (cnpjPK, nome, contato) values
 ('11.111.111/0001-11', 'Papel & Cia',        'vendas@papelecia.example | (11) 4000-1111'),
 ('22.222.222/0001-22', 'TechSul Distribuidora','comercial@techsul.example | (11) 4000-2222'),
 ('33.333.333/0001-33', 'Limpa Mais',          'contato@limpamais.example | (11) 4000-3333');

insert into Produto (nome, descricao, preco, qtde, categoriaIdFK, fornecedorFK) values
 ('Resma A4 500fls',  'Papel sulfite branco 75g',        28.90, 40, 1, '11.111.111/0001-11'),
 ('Caneta azul',      'Caixa com 50 unidades',           32.00,  4, 1, '11.111.111/0001-11'),
 ('Mouse USB',        'Mouse óptico 1200dpi',            24.50,  0, 2, '22.222.222/0001-22'),
 ('Teclado ABNT2',    'Teclado USB com fio',             59.90, 12, 2, '22.222.222/0001-22'),
 ('Detergente 500ml', 'Neutro',                           2.99, 60, 3, '33.333.333/0001-33'),
 ('Café 500g',        'Torrado e moído',                 18.50,  3, 4, '33.333.333/0001-33');

insert into Inventario (idProdPK, quantidade, quantidadeMinima)
  select idPK, qtde, 5 from Produto;
