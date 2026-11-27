<%@ page contentType="text/html;charset=utf-8" pageEncoding="utf-8" %>
<%@ page import="java.sql.*,java.util.*,br.saas.inventario.*" %>
<%
final String PAG = "fornecedores.jsp";
boolean podeEscrever = Auth.can(session, "write"), podeExcluir = Auth.can(session, "delete");

if ("POST".equals(request.getMethod())) {
    String acao = Web.p(request, "acao");
    String volta = Web.back(request.getParameter("volta"), PAG);
    if (!Web.csrfOk(request)) {
        Web.flash(session, "erro", "Formulário expirado. Tente novamente.");
    } else {
        try (Connection c = Db.get()) {
            if ("salvar".equals(acao) && podeEscrever) {
                String original = Web.p(request, "original"), cnpj = Web.p(request, "cnpj");
                String nome = Web.p(request, "nome"), contato = Web.p(request, "contato");
                if (nome.isEmpty() || nome.length() > 50 || contato.isEmpty() || contato.length() > 50) {
                    Web.flash(session, "erro", "Nome e contato são obrigatórios (até 50 caracteres).");
                } else if (original.isEmpty()) {
                    if (!Web.cnpjValido(cnpj)) {
                        Web.flash(session, "erro", "CNPJ no formato 00.000.000/0000-00.");
                    } else {
                        try (PreparedStatement ps = c.prepareStatement("INSERT INTO Fornecedor (cnpjPK, nome, contato) VALUES (?,?,?)")) {
                            ps.setString(1, cnpj); ps.setString(2, nome); ps.setString(3, contato); ps.executeUpdate();
                        }
                        Web.flash(session, "ok", "Fornecedor adicionado.");
                    }
                } else {
                    try (PreparedStatement ps = c.prepareStatement("UPDATE Fornecedor SET nome=?, contato=? WHERE cnpjPK=?")) {
                        ps.setString(1, nome); ps.setString(2, contato); ps.setString(3, original); ps.executeUpdate();
                    }
                    Web.flash(session, "ok", "Fornecedor atualizado.");
                }
            } else if ("excluir".equals(acao) && podeExcluir) {
                try (PreparedStatement ps = c.prepareStatement("DELETE FROM Fornecedor WHERE cnpjPK=?")) {
                    ps.setString(1, Web.p(request, "cnpj")); ps.executeUpdate();
                }
                Web.flash(session, "ok", "Fornecedor excluído.");
            } else {
                Web.flash(session, "erro", "Ação não permitida para o seu perfil.");
            }
        } catch (SQLException e) {
            application.log("fornecedores", e);
            Web.flash(session, "erro", Web.msgErro(e));
        }
    }
    response.sendRedirect(volta);
    return;
}

String busca = Web.p(request, "nome"), tipo = Web.p(request, "tipo");
String editar = Web.p(request, "editar"), itens = Web.p(request, "itens");
int pagina = Math.max(1, Web.toInt(Web.p(request, "pagina"), 1));
int total = 0;
List<String[]> linhas = new ArrayList<>(), prods = new ArrayList<>();
String[] edit = null; String nomeItens = "";

try (Connection c = Db.get()) {
    StringBuilder w = new StringBuilder(" WHERE 1=1");
    List<Object> ps = new ArrayList<>();
    if (!busca.isEmpty()) { w.append(" AND f.nome LIKE ?"); ps.add("%" + busca + "%"); }
    if (!tipo.isEmpty()) {
        w.append(" AND EXISTS (SELECT 1 FROM Produto p JOIN Categoria c ON c.idPK=p.categoriaIdFK WHERE p.fornecedorFK=f.cnpjPK AND c.tipo LIKE ?)");
        ps.add("%" + tipo + "%");
    }
    total = Db.count(c, "SELECT COUNT(*) FROM Fornecedor f" + w, ps);
    int maxPag = Math.max(1, (total + Web.PAGE_SIZE - 1) / Web.PAGE_SIZE);
    pagina = Math.min(pagina, maxPag);
    List<Object> p2 = new ArrayList<>(ps);
    p2.add(Web.PAGE_SIZE); p2.add((pagina - 1) * Web.PAGE_SIZE);
    try (PreparedStatement st = c.prepareStatement(
            "SELECT f.cnpjPK, f.nome, f.contato, (SELECT GROUP_CONCAT(DISTINCT c.tipo ORDER BY c.tipo SEPARATOR ', ') " +
            "FROM Produto p JOIN Categoria c ON c.idPK=p.categoriaIdFK WHERE p.fornecedorFK=f.cnpjPK) " +
            "FROM Fornecedor f" + w + " ORDER BY f.nome LIMIT ? OFFSET ?")) {
        Db.bind(st, p2);
        try (ResultSet rs = st.executeQuery()) {
            while (rs.next()) {
                String[] r = {rs.getString(1), rs.getString(2), rs.getString(3), rs.getString(4) == null ? "—" : rs.getString(4)};
                linhas.add(r);
            }
        }
    }
    if (!editar.isEmpty()) {
        try (PreparedStatement st = c.prepareStatement("SELECT cnpjPK, nome, contato FROM Fornecedor WHERE cnpjPK=?")) {
            st.setString(1, editar);
            try (ResultSet rs = st.executeQuery()) {
                if (rs.next()) edit = new String[]{rs.getString(1), rs.getString(2), rs.getString(3)};
            }
        }
    }
    if (!itens.isEmpty()) {
        try (PreparedStatement st = c.prepareStatement(
                "SELECT p.idPK, p.nome, ca.tipo, " + Web.QTD + ", " + Web.STATUS + ", p.preco FROM Produto p " +
                "JOIN Categoria ca ON ca.idPK=p.categoriaIdFK LEFT JOIN Inventario i ON i.idProdPK=p.idPK " +
                "WHERE p.fornecedorFK=? ORDER BY p.nome")) {
            st.setString(1, itens);
            try (ResultSet rs = st.executeQuery()) {
                while (rs.next()) prods.add(new String[]{rs.getString(1), rs.getString(2), rs.getString(3), rs.getString(4), rs.getString(5), rs.getString(6)});
            }
        }
        try (PreparedStatement st = c.prepareStatement("SELECT nome FROM Fornecedor WHERE cnpjPK=?")) {
            st.setString(1, itens);
            try (ResultSet rs = st.executeQuery()) { if (rs.next()) nomeItens = rs.getString(1); }
        }
    }
} catch (SQLException e) {
    application.log("fornecedores", e);
    Web.flash(session, "erro", "Erro ao carregar fornecedores.");
}
String qs = Web.qs("nome", busca, "tipo", tipo);
boolean novo = "1".equals(Web.p(request, "novo"));
String titulo = "Fornecedores", ativo = PAG;
%>
<%@ include file="/WEB-INF/jspf/header.jspf" %>
<h1>Fornecedores</h1>

<% if (!itens.isEmpty()) { %>
<div class="card tabela">
  <h2>Itens fornecidos por <%=Web.esc(nomeItens.isEmpty() ? itens : nomeItens)%> <a class="btn mini sec" href="<%=PAG%>">fechar</a></h2>
  <table><tr><th>ID</th><th>Produto</th><th>Categoria</th><th class="num">Qtde</th><th>Status</th><th class="num">Preço</th></tr>
  <% for (String[] r : prods) { %>
    <tr><td><%=Web.esc(r[0])%></td><td><%=Web.esc(r[1])%></td><td><%=Web.esc(r[2])%></td>
        <td class="num"><%=Web.esc(r[3])%></td><td><%=Web.badge(r[4])%></td><td class="num"><%=Web.money(r[5])%></td></tr>
  <% } if (prods.isEmpty()) { %><tr><td colspan="6" class="vazio">Este fornecedor não possui produtos.</td></tr><% } %>
  </table>
</div>
<% } %>

<% if (podeEscrever) { boolean ed = edit != null; %>
<div class="card">
  <h2><%=ed ? "Editar fornecedor" : "Novo fornecedor"%></h2>
  <form method="post" action="<%=PAG%>" class="linha"><%=Web.csrfField(session)%>
    <input type="hidden" name="acao" value="salvar"><input type="hidden" name="original" value="<%=ed ? Web.esc(edit[0]) : ""%>">
    <label>CNPJ<input name="cnpj" maxlength="18" required pattern="\d{2}\.\d{3}\.\d{3}/\d{4}-\d{2}" placeholder="00.000.000/0000-00"
        value="<%=ed ? Web.esc(edit[0]) : ""%>" <%=ed ? "readonly" : ""%> <%=novo ? "autofocus" : ""%>></label>
    <label>Nome fantasia<input name="nome" maxlength="50" required value="<%=ed ? Web.esc(edit[1]) : ""%>"></label>
    <label>Contato<input name="contato" maxlength="50" required value="<%=ed ? Web.esc(edit[2]) : ""%>"></label>
    <button><%=ed ? "Salvar" : "Adicionar"%></button>
    <% if (ed) { %><a class="btn sec" href="<%=PAG%>">Cancelar</a><% } %>
  </form>
</div>
<% } %>

<div class="card">
  <form method="get" action="<%=PAG%>" class="linha">
    <label>Nome fantasia<input name="nome" value="<%=Web.esc(busca)%>"></label>
    <label>Tipo/categoria que fornece<input name="tipo" value="<%=Web.esc(tipo)%>"></label>
    <button>Buscar</button><a class="btn sec" href="<%=PAG%>">Limpar</a>
  </form>
</div>

<div class="card tabela">
<table>
  <tr><th>CNPJ</th><th>Nome fantasia</th><th>Contato</th><th>Tipos fornecidos</th><th>Ações</th></tr>
<% for (String[] l : linhas) { %>
  <tr>
    <td><%=Web.esc(l[0])%></td><td><%=Web.esc(l[1])%></td><td><%=Web.esc(l[2])%></td><td><%=Web.esc(l[3])%></td>
    <td class="acoes">
      <a class="btn mini sec" href="?itens=<%=Web.url(l[0])%><%=Web.esc(qs)%>">Itens</a>
      <% if (podeEscrever) { %><a class="btn mini sec" href="?editar=<%=Web.url(l[0])%><%=Web.esc(qs)%>">Editar</a><% } %>
      <% if (podeExcluir) { %>
      <form method="post" action="<%=PAG%>" class="inline" onsubmit="return confirm('Excluir este fornecedor?')">
        <%=Web.csrfField(session)%><input type="hidden" name="acao" value="excluir"><input type="hidden" name="cnpj" value="<%=Web.esc(l[0])%>">
        <button class="mini perigo">Excluir</button></form>
      <% } %>
    </td>
  </tr>
<% } if (linhas.isEmpty()) { %><tr><td colspan="5" class="vazio">Nenhum fornecedor encontrado.</td></tr><% } %>
</table>
<%@ include file="/WEB-INF/jspf/paginacao.jspf" %>
</div>
<%@ include file="/WEB-INF/jspf/footer.jspf" %>
