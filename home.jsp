<%@ page contentType="text/html;charset=utf-8" pageEncoding="utf-8" %>
<%@ page import="java.sql.*,java.util.*,br.saas.inventario.*" %>
<%
boolean podeEscrever = Auth.can(session, "write"), podeExcluir = Auth.can(session, "delete");
int nOk = 0, nAcabando = 0, nEsgotado = 0, nForn = 0, nCat = 0;
List<String[]> criticos = new ArrayList<>(), produtos = new ArrayList<>(), cats = new ArrayList<>();

try (Connection c = Db.get()) {
    String from = " FROM Produto p LEFT JOIN Inventario i ON i.idProdPK=p.idPK";
    try (Statement st = c.createStatement();
         ResultSet rs = st.executeQuery("SELECT s, COUNT(*) FROM (SELECT " + Web.STATUS + " AS s" + from + ") t GROUP BY s")) {
        while (rs.next()) {
            switch (rs.getString(1)) {
                case "OK" -> nOk = rs.getInt(2);
                case "ACABANDO" -> nAcabando = rs.getInt(2);
                default -> nEsgotado = rs.getInt(2);
            }
        }
    }
    nForn = Db.count(c, "SELECT COUNT(*) FROM Fornecedor", new ArrayList<>());
    nCat = Db.count(c, "SELECT COUNT(*) FROM Categoria", new ArrayList<>());
    try (Statement st = c.createStatement();
         ResultSet rs = st.executeQuery("SELECT p.idPK, p.nome, " + Web.QTD + ", " + Web.STATUS + ", f.nome, f.contato" + from +
                 " JOIN Fornecedor f ON f.cnpjPK=p.fornecedorFK WHERE (" + Web.STATUS + ") <> 'OK' " +
                 "ORDER BY FIELD(" + Web.STATUS + ",'ESGOTADO','ACABANDO'), p.nome LIMIT 8")) {
        while (rs.next()) criticos.add(new String[]{rs.getString(1), rs.getString(2), rs.getString(3), rs.getString(4), rs.getString(5), rs.getString(6)});
    }
    try (Statement st = c.createStatement(); ResultSet rs = st.executeQuery("SELECT idPK, nome FROM Produto ORDER BY nome")) {
        while (rs.next()) produtos.add(new String[]{rs.getString(1), rs.getString(2)});
    }
    try (Statement st = c.createStatement(); ResultSet rs = st.executeQuery("SELECT idPK, tipo FROM Categoria ORDER BY tipo")) {
        while (rs.next()) cats.add(new String[]{rs.getString(1), rs.getString(2)});
    }
} catch (SQLException e) {
    application.log("home", e);
    Web.flash(session, "erro", "Erro ao carregar o resumo.");
}
String titulo = "Home", ativo = "home.jsp";
%>
<%@ include file="/WEB-INF/jspf/header.jspf" %>
<h1>Visão geral</h1>

<div class="grid">
  <div class="card kpi ok"><b><%=nOk%></b>Quantidade OK</div>
  <div class="card kpi acabando"><b><%=nAcabando%></b>Acabando</div>
  <div class="card kpi esgotado"><b><%=nEsgotado%></b>Esgotados</div>
</div>

<div class="card tabela">
  <h2>Resumo</h2>
  <table>
    <tr><th>Situação</th><th class="num">Produtos</th><th></th></tr>
    <tr><td><%=Web.badge("OK")%></td><td class="num"><%=nOk%></td><td><a href="inventario.jsp?status=OK">ver</a></td></tr>
    <tr><td><%=Web.badge("ACABANDO")%></td><td class="num"><%=nAcabando%></td><td><a href="inventario.jsp?status=ACABANDO">ver</a></td></tr>
    <tr><td><%=Web.badge("ESGOTADO")%></td><td class="num"><%=nEsgotado%></td><td><a href="inventario.jsp?status=ESGOTADO">ver</a></td></tr>
    <tr><th>Total</th><th class="num"><%=nOk + nAcabando + nEsgotado%></th><th></th></tr>
  </table>
  <p style="color:var(--mut);margin:8px 0 0"><%=nForn%> fornecedor(es) · <%=nCat%> categoria(s)</p>
</div>

<div class="grid">
  <a class="btn grande" href="fornecedores.jsp">🏭 Fornecedores</a>
  <a class="btn grande" href="inventario.jsp">📋 Inventário</a>
  <a class="btn grande" href="produtos.jsp">🏷️ Produtos</a>
  <a class="btn grande" href="categorias.jsp">🗂️ Categorias</a>
</div>
<br>

<% if (podeEscrever) { %>
<div class="card">
  <h2>Atalhos</h2>

  <h3>Atualizar quantidade de um produto</h3>
  <form method="post" action="inventario.jsp" class="linha"><%=Web.csrfField(session)%>
    <input type="hidden" name="acao" value="atualizar"><input type="hidden" name="volta" value="home.jsp">
    <label>Produto<select name="id" required>
      <% for (String[] p : produtos) { %><option value="<%=p[0]%>"><%=Web.esc(p[1])%></option><% } %></select></label>
    <label>Nova qtde<input class="peq" type="number" min="0" name="quantidade" required></label>
    <label>Mínimo (opcional)<input class="peq" type="number" min="0" name="minimo"></label>
    <button<%=produtos.isEmpty() ? " disabled" : ""%>>Atualizar</button>
  </form>
  <p style="color:var(--mut);font-size:13px">O status é calculado: 0 = esgotado; até o mínimo = acabando; acima = OK.</p>

  <h3>Novo fornecedor</h3>
  <form method="post" action="fornecedores.jsp" class="linha"><%=Web.csrfField(session)%>
    <input type="hidden" name="acao" value="salvar"><input type="hidden" name="volta" value="home.jsp">
    <label>CNPJ<input name="cnpj" required maxlength="18" pattern="\d{2}\.\d{3}\.\d{3}/\d{4}-\d{2}" placeholder="00.000.000/0000-00"></label>
    <label>Nome fantasia<input name="nome" required maxlength="50"></label>
    <label>Contato<input name="contato" required maxlength="50"></label>
    <button>Adicionar</button>
  </form>

  <h3>Nova categoria</h3>
  <form method="post" action="categorias.jsp" class="linha"><%=Web.csrfField(session)%>
    <input type="hidden" name="acao" value="salvar"><input type="hidden" name="volta" value="home.jsp">
    <label>Tipo<input name="tipo" required maxlength="50"></label><button>Adicionar</button>
  </form>

  <% if (podeExcluir) { %>
  <h3>Excluir categoria</h3>
  <form method="post" action="categorias.jsp" class="linha" onsubmit="return confirm('Excluir a categoria selecionada?')">
    <%=Web.csrfField(session)%><input type="hidden" name="acao" value="excluir"><input type="hidden" name="volta" value="home.jsp">
    <label>Categoria<select name="id" required>
      <% for (String[] k : cats) { %><option value="<%=k[0]%>"><%=Web.esc(k[1])%></option><% } %></select></label>
    <button class="perigo"<%=cats.isEmpty() ? " disabled" : ""%>>Excluir</button>
  </form>
  <% } %>
</div>
<% } %>

<div class="card tabela">
  <h2>Precisam de reposição <a class="btn mini sec" href="inventario.jsp?visao=controle">ver todos</a></h2>
  <table><tr><th>Produto</th><th class="num">Qtde</th><th>Status</th><th>Fornecedor</th><th>Contato</th></tr>
  <% for (String[] r : criticos) { %>
    <tr><td><%=Web.esc(r[1])%></td><td class="num"><%=Web.esc(r[2])%></td><td><%=Web.badge(r[3])%></td>
        <td><%=Web.esc(r[4])%></td><td><%=Web.esc(r[5])%></td></tr>
  <% } if (criticos.isEmpty()) { %><tr><td colspan="5" class="vazio">Tudo certo: nenhum item crítico.</td></tr><% } %>
  </table>
</div>
<%@ include file="/WEB-INF/jspf/footer.jspf" %>
