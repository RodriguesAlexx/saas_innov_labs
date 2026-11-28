<%@ page contentType="text/html;charset=utf-8" pageEncoding="utf-8" %>
<%@ page import="java.sql.*,java.util.*,java.math.BigDecimal,br.saas.inventario.*" %>
<%
final String PAG = "produtos.jsp";
boolean podeEscrever = Auth.can(session, "write"), podeExcluir = Auth.can(session, "delete");

if ("POST".equals(request.getMethod())) {
    String acao = Web.p(request, "acao");
    String volta = Web.back(request.getParameter("volta"), PAG);
    if (!Web.csrfOk(request)) {
        Web.flash(session, "erro", "Formulário expirado. Tente novamente.");
    } else {
        try (Connection c = Db.get()) {
            if ("salvar".equals(acao) && podeEscrever) {
                String id = Web.p(request, "id"), nome = Web.p(request, "nome"), desc = Web.p(request, "descricao");
                String forn = Web.p(request, "fornecedor");
                int cat = Web.toInt(Web.p(request, "categoria"), -1);
                BigDecimal preco = Web.toDec(Web.p(request, "preco"));
                int qtde = Math.max(0, Web.toInt(Web.p(request, "qtde"), 0));
                int min = Math.max(0, Web.toInt(Web.p(request, "minimo"), 5));
                if (nome.isEmpty() || nome.length() > 50 || desc.isEmpty() || desc.length() > 200 || cat < 0 || forn.isEmpty()
                        || preco == null || preco.signum() < 0 || preco.compareTo(new BigDecimal("99999999.99")) > 0) {
                    Web.flash(session, "erro", "Preencha nome (até 50), descrição (até 200), preço válido, categoria e fornecedor.");
                } else if (id.isEmpty()) {
                    c.setAutoCommit(false);
                    try {
                        int novoId;
                        try (PreparedStatement ps = c.prepareStatement(
                                "INSERT INTO Produto (nome, descricao, preco, qtde, categoriaIdFK, fornecedorFK) VALUES (?,?,?,?,?,?)",
                                Statement.RETURN_GENERATED_KEYS)) {
                            ps.setString(1, nome); ps.setString(2, desc); ps.setBigDecimal(3, preco); ps.setInt(4, qtde);
                            ps.setInt(5, cat); ps.setString(6, forn); ps.executeUpdate();
                            try (ResultSet k = ps.getGeneratedKeys()) { k.next(); novoId = k.getInt(1); }
                        }
                        Db.ajustarEstoque(c, novoId, qtde, min);
                        c.commit();
                        Web.flash(session, "ok", "Produto adicionado (ID " + novoId + ").");
                    } catch (SQLException e) { c.rollback(); throw e; }
                } else {
                    try (PreparedStatement ps = c.prepareStatement(
                            "UPDATE Produto SET nome=?, descricao=?, preco=?, categoriaIdFK=?, fornecedorFK=? WHERE idPK=?")) {
                        ps.setString(1, nome); ps.setString(2, desc); ps.setBigDecimal(3, preco);
                        ps.setInt(4, cat); ps.setString(5, forn); ps.setInt(6, Web.toInt(id, -1)); ps.executeUpdate();
                    }
                    Web.flash(session, "ok", "Produto atualizado.");
                }
            } else if ("excluir".equals(acao) && podeExcluir) {
                try (PreparedStatement ps = c.prepareStatement("DELETE FROM Produto WHERE idPK=?")) {   // Inventario: ON DELETE CASCADE
                    ps.setInt(1, Web.toInt(Web.p(request, "id"), -1)); ps.executeUpdate();
                }
                Web.flash(session, "ok", "Produto excluído.");
            } else {
                Web.flash(session, "erro", "Ação não permitida para o seu perfil.");
            }
        } catch (SQLException e) {
            application.log("produtos", e);
            Web.flash(session, "erro", Web.msgErro(e));
        }
    }
    response.sendRedirect(volta);
    return;
}

String busca = Web.p(request, "nome"), idBusca = Web.p(request, "id"), cat = Web.p(request, "cat");
String editar = Web.p(request, "editar");
int pagina = Math.max(1, Web.toInt(Web.p(request, "pagina"), 1));
int total = 0;
List<String[]> linhas = new ArrayList<>(), cats = new ArrayList<>(), forns = new ArrayList<>();
String[] edit = null;

try (Connection c = Db.get()) {
    StringBuilder w = new StringBuilder(" WHERE 1=1");
    List<Object> ps = new ArrayList<>();
    if (!busca.isEmpty()) { w.append(" AND p.nome LIKE ?"); ps.add("%" + busca + "%"); }
    if (!idBusca.isEmpty()) { w.append(" AND p.idPK = ?"); ps.add(Web.toInt(idBusca, -1)); }
    if (!cat.isEmpty()) { w.append(" AND p.categoriaIdFK = ?"); ps.add(Web.toInt(cat, -1)); }
    String from = " FROM Produto p JOIN Categoria ca ON ca.idPK=p.categoriaIdFK JOIN Fornecedor f ON f.cnpjPK=p.fornecedorFK";
    total = Db.count(c, "SELECT COUNT(*)" + from + w, ps);
    pagina = Math.min(pagina, Math.max(1, (total + Web.PAGE_SIZE - 1) / Web.PAGE_SIZE));
    List<Object> p2 = new ArrayList<>(ps);
    p2.add(Web.PAGE_SIZE); p2.add((pagina - 1) * Web.PAGE_SIZE);
    try (PreparedStatement st = c.prepareStatement(
            "SELECT p.idPK, p.nome, p.descricao, p.preco, ca.tipo, f.nome, p.categoriaIdFK, p.fornecedorFK" + from + w +
            " ORDER BY p.nome LIMIT ? OFFSET ?")) {
        Db.bind(st, p2);
        try (ResultSet rs = st.executeQuery()) {
            while (rs.next()) {
                String[] r = new String[8];
                for (int i = 0; i < 8; i++) r[i] = rs.getString(i + 1);
                linhas.add(r);
                if (r[0].equals(editar)) edit = r;
            }
        }
    }
    if (!editar.isEmpty() && edit == null) {   // produto fora da página/filtro atual
        try (PreparedStatement st = c.prepareStatement(
                "SELECT p.idPK, p.nome, p.descricao, p.preco, '', '', p.categoriaIdFK, p.fornecedorFK FROM Produto p WHERE p.idPK=?")) {
            st.setInt(1, Web.toInt(editar, -1));
            try (ResultSet rs = st.executeQuery()) {
                if (rs.next()) { edit = new String[8]; for (int i = 0; i < 8; i++) edit[i] = rs.getString(i + 1); }
            }
        }
    }
    try (Statement st = c.createStatement(); ResultSet rs = st.executeQuery("SELECT idPK, tipo FROM Categoria ORDER BY tipo")) {
        while (rs.next()) cats.add(new String[]{rs.getString(1), rs.getString(2)});
    }
    try (Statement st = c.createStatement(); ResultSet rs = st.executeQuery("SELECT cnpjPK, nome FROM Fornecedor ORDER BY nome")) {
        while (rs.next()) forns.add(new String[]{rs.getString(1), rs.getString(2)});
    }
} catch (SQLException e) {
    application.log("produtos", e);
    Web.flash(session, "erro", "Erro ao carregar produtos.");
}
String qs = Web.qs("nome", busca, "id", idBusca, "cat", cat);
boolean ed = edit != null;
String titulo = "Produtos", ativo = PAG;
%>
<%@ include file="/WEB-INF/jspf/header.jspf" %>
<h1>Produtos <a class="btn sec" href="categorias.jsp">Categorias</a></h1>

<% if (podeEscrever) { %>
<div class="card">
  <h2><%=ed ? "Editar produto #" + Web.esc(edit[0]) : "Novo produto"%></h2>
  <% if (cats.isEmpty() || forns.isEmpty()) { %>
    <p class="vazio">Cadastre ao menos uma <a href="categorias.jsp">categoria</a> e um <a href="fornecedores.jsp">fornecedor</a> antes de criar produtos.</p>
  <% } else { %>
  <form method="post" action="<%=PAG%>" class="linha"><%=Web.csrfField(session)%>
    <input type="hidden" name="acao" value="salvar"><input type="hidden" name="id" value="<%=ed ? Web.esc(edit[0]) : ""%>">
    <label>Nome<input name="nome" maxlength="50" required value="<%=ed ? Web.esc(edit[1]) : ""%>"></label>
    <label>Descrição<input name="descricao" maxlength="200" required value="<%=ed ? Web.esc(edit[2]) : ""%>"></label>
    <label>Preço (R$)<input name="preco" class="peq" required inputmode="decimal" value="<%=ed ? Web.esc(edit[3]) : ""%>"></label>
    <label>Categoria<select name="categoria">
      <% for (String[] k : cats) { %><option value="<%=k[0]%>"<%=ed ? Web.sel(edit[6], k[0]) : ""%>><%=Web.esc(k[1])%></option><% } %></select></label>
    <label>Fornecedor<select name="fornecedor">
      <% for (String[] f : forns) { %><option value="<%=Web.esc(f[0])%>"<%=ed ? Web.sel(edit[7], f[0]) : ""%>><%=Web.esc(f[1])%></option><% } %></select></label>
    <% if (!ed) { %>
    <label>Qtde inicial<input name="qtde" class="peq" type="number" min="0" value="0"></label>
    <label>Mínimo<input name="minimo" class="peq" type="number" min="0" value="5"></label>
    <% } %>
    <button><%=ed ? "Salvar" : "Adicionar"%></button>
    <% if (ed) { %><a class="btn sec" href="<%=PAG%>">Cancelar</a><% } %>
  </form>
  <% if (ed) { %><p style="color:var(--mut);font-size:13px">A quantidade é ajustada em <a href="inventario.jsp">Inventário</a>.</p><% } %>
  <% } %>
</div>
<% } %>

<div class="card">
  <form method="get" action="<%=PAG%>" class="linha">
    <label>Nome<input name="nome" value="<%=Web.esc(busca)%>"></label>
    <label>ID<input name="id" class="peq" value="<%=Web.esc(idBusca)%>"></label>
    <label>Categoria<select name="cat"><option value="">Todas</option>
      <% for (String[] k : cats) { %><option value="<%=k[0]%>"<%=Web.sel(cat, k[0])%>><%=Web.esc(k[1])%></option><% } %></select></label>
    <button>Buscar</button><a class="btn sec" href="<%=PAG%>">Limpar</a>
  </form>
</div>

<div class="card tabela">
<table>
  <tr><th>ID</th><th>Nome</th><th>Descrição</th><th class="num">Preço</th><th>Categoria</th><th>Fornecedor</th><th>Ações</th></tr>
<% for (String[] l : linhas) { %>
  <tr>
    <td><%=Web.esc(l[0])%></td><td><%=Web.esc(l[1])%></td><td><%=Web.esc(l[2])%></td><td class="num"><%=Web.money(l[3])%></td>
    <td><%=Web.esc(l[4])%></td><td><%=Web.esc(l[5])%></td>
    <td class="acoes">
      <% if (podeEscrever) { %><a class="btn mini sec" href="?editar=<%=Web.esc(l[0])%><%=Web.esc(qs)%>">Editar</a><% } %>
      <% if (podeExcluir) { %>
      <form method="post" action="<%=PAG%>" class="inline" onsubmit="return confirm('Excluir este produto e seu estoque?')">
        <%=Web.csrfField(session)%><input type="hidden" name="acao" value="excluir"><input type="hidden" name="id" value="<%=Web.esc(l[0])%>">
        <button class="mini perigo">Excluir</button></form>
      <% } %>
    </td>
  </tr>
<% } if (linhas.isEmpty()) { %><tr><td colspan="7" class="vazio">Nenhum produto encontrado.</td></tr><% } %>
</table>
<%@ include file="/WEB-INF/jspf/paginacao.jspf" %>
</div>
<%@ include file="/WEB-INF/jspf/footer.jspf" %>
