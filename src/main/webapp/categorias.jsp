<%@ page contentType="text/html;charset=utf-8" pageEncoding="utf-8" %>
<%@ page import="java.sql.*,java.util.*,br.saas.inventario.*" %>
<%
final String PAG = "categorias.jsp";
boolean podeEscrever = Auth.can(session, "write"), podeExcluir = Auth.can(session, "delete");

if ("POST".equals(request.getMethod())) {
    String acao = Web.p(request, "acao");
    String volta = Web.back(request.getParameter("volta"), PAG);
    if (!Web.csrfOk(request)) {
        Web.flash(session, "erro", "Formulário expirado. Tente novamente.");
    } else {
        try (Connection c = Db.get()) {
            if ("salvar".equals(acao) && podeEscrever) {
                String id = Web.p(request, "id"), tipo = Web.p(request, "tipo");
                if (tipo.isEmpty() || tipo.length() > 50) {
                    Web.flash(session, "erro", "Informe o tipo da categoria (até 50 caracteres).");
                } else if (id.isEmpty()) {
                    try (PreparedStatement ps = c.prepareStatement("INSERT INTO Categoria (tipo) VALUES (?)")) {
                        ps.setString(1, tipo); ps.executeUpdate();
                    }
                    Web.flash(session, "ok", "Categoria adicionada.");
                } else {
                    try (PreparedStatement ps = c.prepareStatement("UPDATE Categoria SET tipo=? WHERE idPK=?")) {
                        ps.setString(1, tipo); ps.setInt(2, Web.toInt(id, -1)); ps.executeUpdate();
                    }
                    Web.flash(session, "ok", "Categoria atualizada.");
                }
            } else if ("excluir".equals(acao) && podeExcluir) {
                try (PreparedStatement ps = c.prepareStatement("DELETE FROM Categoria WHERE idPK=?")) {
                    ps.setInt(1, Web.toInt(Web.p(request, "id"), -1)); ps.executeUpdate();
                }
                Web.flash(session, "ok", "Categoria excluída.");
            } else {
                Web.flash(session, "erro", "Ação não permitida para o seu perfil.");
            }
        } catch (SQLException e) {
            application.log("categorias", e);
            Web.flash(session, "erro", Web.msgErro(e));
        }
    }
    response.sendRedirect(volta);
    return;
}

List<String[]> linhas = new ArrayList<>();
String editId = Web.p(request, "editar"), editTipo = "";
try (Connection c = Db.get();
     PreparedStatement ps = c.prepareStatement(
         "SELECT c.idPK, c.tipo, COUNT(p.idPK) FROM Categoria c LEFT JOIN Produto p ON p.categoriaIdFK = c.idPK " +
         "GROUP BY c.idPK, c.tipo ORDER BY c.tipo");
     ResultSet rs = ps.executeQuery()) {
    while (rs.next()) {
        linhas.add(new String[]{rs.getString(1), rs.getString(2), rs.getString(3)});
        if (rs.getString(1).equals(editId)) editTipo = rs.getString(2);
    }
} catch (SQLException e) {
    application.log("categorias", e);
    Web.flash(session, "erro", "Erro ao carregar categorias.");
}
if (editTipo.isEmpty()) editId = "";

String titulo = "Categorias", ativo = PAG;
%>
<%@ include file="/WEB-INF/jspf/header.jspf" %>
<h1>Categorias</h1>

<% if (podeEscrever) { %>
<div class="card">
  <h2><%=editId.isEmpty() ? "Nova categoria" : "Editar categoria #" + Web.esc(editId)%></h2>
  <form method="post" action="<%=PAG%>" class="linha"><%=Web.csrfField(session)%>
    <input type="hidden" name="acao" value="salvar"><input type="hidden" name="id" value="<%=Web.esc(editId)%>">
    <label>Tipo<input name="tipo" maxlength="50" required value="<%=Web.esc(editTipo)%>"></label>
    <button><%=editId.isEmpty() ? "Adicionar" : "Salvar"%></button>
    <% if (!editId.isEmpty()) { %><a class="btn sec" href="<%=PAG%>">Cancelar</a><% } %>
  </form>
</div>
<% } %>

<div class="card tabela">
<table>
  <tr><th>ID</th><th>Categoria</th><th class="num">Itens (produtos)</th><th>Ações</th></tr>
<% for (String[] l : linhas) { %>
  <tr>
    <td><%=Web.esc(l[0])%></td><td><%=Web.esc(l[1])%></td><td class="num"><%=Web.esc(l[2])%></td>
    <td class="acoes">
      <a class="btn mini sec" href="produtos.jsp?cat=<%=Web.esc(l[0])%>">Ver produtos</a>
      <% if (podeEscrever) { %><a class="btn mini sec" href="?editar=<%=Web.esc(l[0])%>">Editar</a><% } %>
      <% if (podeExcluir) { %>
      <form method="post" action="<%=PAG%>" class="inline" onsubmit="return confirm('Excluir esta categoria?')">
        <%=Web.csrfField(session)%><input type="hidden" name="acao" value="excluir"><input type="hidden" name="id" value="<%=Web.esc(l[0])%>">
        <button class="mini perigo">Excluir</button></form>
      <% } %>
    </td>
  </tr>
<% } if (linhas.isEmpty()) { %><tr><td colspan="4" class="vazio">Nenhuma categoria cadastrada.</td></tr><% } %>
</table>
</div>
<p><a class="btn sec" href="produtos.jsp">← Produtos</a></p>
<%@ include file="/WEB-INF/jspf/footer.jspf" %>
