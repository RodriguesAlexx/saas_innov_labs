-- Autenticação/autorização (evolução da tabela autenticacaoMais de sodux.sql)
-- Executar DEPOIS de CRM_mini.sql:  mysql -u saas -psaas < conf/mysql/02_autenticacao.sql
use controle_de_inventario;

create table if not exists autenticacaoMais (
  usuario                   varchar(50)  not null primary key,
  senha                     char(64)     not null,            -- SHA-256(salt + senha) em hex
  salt                      char(32)     not null,
  perfil                    enum('ADMIN','OPERADOR','CONSULTA') not null default 'CONSULTA',
  tokenVigente              varchar(100) null,                -- token da sessão ativa (null = sem sessão)
  sessaoUltima              varchar(100) null,                -- id da última sessão HTTP
  dataHoraUltimaAutorizacao datetime     null
);

-- Usuários de exemplo (TROQUE AS SENHAS em produção!)
--   administrador / mais!        -> ADMIN    (tudo)
--   operador      / operador!    -> OPERADOR (inclui e altera, não exclui)
--   consulta      / consulta!    -> CONSULTA (somente leitura)
set @s = hex(random_bytes(16));
insert ignore into autenticacaoMais (usuario, senha, salt, perfil) values ('administrador', sha2(concat(@s,'mais!'),256), @s, 'ADMIN');
set @s = hex(random_bytes(16));
insert ignore into autenticacaoMais (usuario, senha, salt, perfil) values ('operador', sha2(concat(@s,'operador!'),256), @s, 'OPERADOR');
set @s = hex(random_bytes(16));
insert ignore into autenticacaoMais (usuario, senha, salt, perfil) values ('consulta', sha2(concat(@s,'consulta!'),256), @s, 'CONSULTA');
