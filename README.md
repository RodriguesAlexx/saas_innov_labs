# 📦 SaaS Inventário (mini)

Serviço simples de **controle de inventário** para pequenas e médias empresas, com **autenticação, autorização e controle de sessão**.

**Desenvolvedores/donos:** Ana Beatriz Rodrigues de Melo [ana.rmelo@aluno.impacta.edu.br](mailto:ana.rmelo@aluno.impacta.edu.br), Lucas Rodrigues Melo [lucas.2500289@aluno.impacta.edu.br](mailto:lucas.2500289@aluno.impacta.edu.br) e Thais Yosely Cocarico Amaru [thais.amaru@aluno.impacta.edu.br](mailto:thais.amaru@aluno.impacta.edu.br)

**Stack:** VMware Workstation 17 · Ubuntu Server 26.04 LTS · MySQL 8.4 · Tomcat 10.1 (Jakarta EE 10) · JSP/Servlet/JDBC · Java 17+.

> Evolução do projeto *Software As A Service Infrastructure – a mini version*: o fluxo `index → login → página protegida`,
> a tabela `autenticacaoMais` e o "token vigente" por sessão (de `login.jsp`/`autorizo.jsp`) foram mantidos e endurecidos.

## Páginas e funções

| Página | Conteúdo |
|---|---|
| **Home** `home.jsp` | KPIs e tabela resumo (qtde **OK / acabando / esgotados**), botões para as demais páginas, **atalhos** (atualizar qtde, novo fornecedor, nova categoria, excluir categoria) e lista dos itens que precisam de reposição |
| **Fornecedores** `fornecedores.jsp` | Tabela **paginada (20 linhas/página)**; busca por **nome fantasia** e por **tipo/categoria que fornece**; adicionar, atualizar, excluir e **Itens** (produtos fornecidos por X) |
| **Inventário** `inventario.jsp` | Tabela paginada; busca por **produto, categoria e status**; **Visão de controle** (nome, qtde, status, contato do fornecedor – só o que precisa repor); ajuste de qtde/mínimo na linha |
| **Produtos** `produtos.jsp` | Tabela paginada; busca por **nome, ID e categoria**; adicionar, atualizar, excluir; botão para **Categorias** |
| **Categorias** `categorias.jsp` | Lista com **quantidade de itens** por categoria; adicionar, atualizar, excluir |

**Status** (calculado a partir de `Inventario`, não armazenado): `qtde = 0` → *Esgotado* · `0 < qtde ≤ mínimo` → *Acabando* · senão *OK*.

## Autenticação, autorização e sessão

```
index.jsp (form) ─POST→ login.jsp ─→ home.jsp
                         │ valida SHA-256(salt+senha) com PreparedStatement
                         │ invalida a sessão antiga e cria outra (anti session-fixation)
                         └ grava tokenVigente aleatório no banco (autenticacaoMais) e na sessão

AuthFilter (/*) em TODA requisição: token da sessão == tokenVigente no banco? senão → index.jsp
Sair (POST + CSRF): zera o token no banco e invalida a sessão
```

* Um novo login do mesmo usuário **derruba a sessão anterior** (token único por usuário).
* Cookie `HttpOnly`, timeout de 30 min, páginas sem cache, cabeçalhos `X-Frame-Options`/`nosniff`.
* **Autorização por perfil**, verificada no servidor em cada ação (não só escondendo botões):

| Perfil | Pode |
|---|---|
| `ADMIN` | Tudo (inclui **excluir**) |
| `OPERADOR` | Consultar, adicionar e atualizar (não exclui) |
| `CONSULTA` | Somente leitura |

* **CSRF** em todo POST · **SQL Injection**: só `PreparedStatement` · **XSS**: toda saída passa por `Web.esc()`.

## Estrutura

```
conf/mysql/CRM_mini.sql          banco controle_de_inventario, usuário saas e tabelas (esquema original)
conf/mysql/02_autenticacao.sql   tabela autenticacaoMais + usuários de exemplo
conf/mysql/03_dados_exemplo.sql  categorias, fornecedores e produtos de demonstração (opcional)
docs/vm-setup.md                 VM: Ubuntu 26.04 + MySQL 8.4 + Tomcat 10
pom.xml                          gera target/inventario.war (inclui driver MySQL)
src/main/java/br/saas/inventario/  Db · Auth · AuthFilter · Web
src/main/webapp/                 index/login · home · fornecedores · inventario · produtos · categorias
src/main/webapp/WEB-INF/         web.xml · jspf (header, footer, paginacao)
```

## Início rápido

```bash
git clone <seu-repo> saas-inventario && cd saas-inventario
sudo mysql < conf/mysql/CRM_mini.sql
mysql -u saas -psaas < conf/mysql/02_autenticacao.sql
mysql -u saas -psaas < conf/mysql/03_dados_exemplo.sql     # opcional
mvn -DskipTests package
sudo cp target/inventario.war /var/lib/tomcat10/webapps/
# http://<IP-da-VM>:8080/inventario/
```

**Acessos de demonstração (TROQUE antes de qualquer uso real):**

| Usuário | Senha | Perfil |
|---|---|---|
| `administrador` | `mais!` | ADMIN |
| `operador` | `operador!` | OPERADOR |
| `consulta` | `consulta!` | CONSULTA |

Conexão: `saas`/`saas` em `localhost:3306/controle_de_inventario`. Para mudar, defina `DB_URL`, `DB_USER`, `DB_PASS` no ambiente do Tomcat (veja `docs/vm-setup.md`).

## Observações sobre o esquema

* `Produto.qtde` é mantida **sincronizada** com `Inventario.quantidade`; a fonte de verdade do estoque é `Inventario`.
* Excluir produto remove seu `Inventario` (`ON DELETE CASCADE`). Excluir categoria/fornecedor com produtos é bloqueado pelo MySQL e a tela avisa.
* O CNPJ é a chave (`varchar(18)`) e deve estar formatado: `00.000.000/0000-00`.

## Limitações / próximos passos

* SHA-256 com salt é didático; em produção use bcrypt/Argon2 (ex.: biblioteca Java dedicada).
* Sem limite de tentativas de login; sem tela de cadastro de usuários/troca de senha (inserir via SQL).
* Usar **HTTPS** (e `<secure>true</secure>` no cookie em `web.xml`); manter MySQL escutando só em `127.0.0.1`; reduzir os privilégios de `saas` para `SELECT, INSERT, UPDATE, DELETE`.
* Conexão por `DriverManager` (sem pool): trocar por `DataSource` (Tomcat JDBC/HikariCP) com mais usuários.
* Sem histórico de movimentações nem multiempresa (*tenant*).

## Licença

MIT (veja `LICENSE`).

## Testar sem a VM (Docker)

```bash
docker compose up --build      # primeira vez leva alguns minutos
# abra http://localhost:8080/   (login: administrador / mais!)
docker compose down -v         # para e apaga o banco de teste
```
Requer Docker Desktop (Windows/Mac) ou Docker Engine (Linux). Ambiente apenas para teste: não use essas senhas em produção.
