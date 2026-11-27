<%@ page contentType="text/html;charset=utf-8" pageEncoding="utf-8" %>
<%@ page import="java.sql.*,java.util.*,br.saas.inventario.*" %>
<%
final String PAG = "inventario.jsp";
boolean podeEscrever = Auth.can(session, "write");

if ("POST".equals(request.getMethod())) {
    String volta = Web.back(request.getParameter("volta"), PAG);
    String retorno = Web.p(request, "retorno");   // preserva filtros/página ao voltar ao inventário
    if (!Web.csrfOk(request)) {
        Web.flash(session, "erro", "Formulário expirado. Tente novamente.");
    } else if (!podeEscrever || !"atualizar".equals(Web.p(request, "acao"))) {
        Web.flash(session, "erro", "Ação não permitida para o seu perfil.");
    } else {
        int id = Web.toInt(Web.p(request, "id"), -1), q = Web.toInt(Web.p(request, "quantidade"), -1);
        String m = Web.p(request, "minimo");
        Integer min = m.isEmpty() ? null : Integer.valueOf(Web.toInt(m, -1));
        if (id < 0 || q < 0 || (min != null && min < 0)) {
            Web.flash(session, "erro", "Informe um produto e quantidades inteiras maiores ou iguais a zero.");
        } else {
            try (Connection c = Db.get()) {
                c.setAutoCommit(false);
                try {
                    try (PreparedStatement ps = c.prepareStatement("SELECT 1 FROM Produto WHERE idPK=?")) {
                        ps.setInt(1, id);
                        try (ResultSet rs = ps.executeQuery()) {
                            if (!rs.next()) throw new SQLException("Produto inexistente", "23000", 1452);
                        }
                    }
                    Db.ajustarEstoque(c, id, q, min);
                    c.commit();
                    Web.flash(session, "ok", "Estoque atualizado.");
                } catch (SQLException e) { c.rollback(); throw e; }
            } catch (SQLException e) {
                application.log("inventario", e);
                Web.flash(session, "erro", Web.msgErro(e));
            }
        }
    }
    response.sendRedirect(volta + (volta.equals(PAG) && !retorno.isEmpty() ? "?" + retorno.replaceAll("[\\r\\n]", "") : ""));
    return;
}

String busca = Web.p(request, "nome"), cat = Web.p(request, "cat"), status = Web.p(request, "status");
boolean controle = "controle".equals(Web.p(request, "visao"));
if (!status.matches("OK|ACABANDO|ESGOTADO")) status = "";
int pagina = Math.max(1, Web.toInt(Web.p(request, "pagina"), 1));
int total = 0;
List<String[]> linhas = new ArrayList<>(), cats = new ArrayList<>();

try (Connection c = Db.get()) {
    StringBuilder w = new StringBuilder(" WHERE 1=1");
    List<Object> ps = new ArrayList<>();
    if (!busca.isEmpty()) { w.append(" AND p.nome LIKE ?"); ps.add("%" + busca + "%"); }
    if (!cat.isEmpty()) { w.append(" AND p.categoriaIdFK = ?"); ps.add(Web.toInt(cat, -1)); }
    if (!status.isEmpty()) { w.append(" AND (" + Web.STATUS + ") = ?"); ps.add(status); }
    else if (controle) w.append(" AND (" + Web.STATUS + ") <> 'OK'");   // visão de controle: só o que exige reposição
    String from = " FROM Produto p JOIN Categoria ca ON ca.idPK=p.categoriaIdFK JOIN Fornecedor f ON f.cnpjPK=p.fornecedorFK " +
                  "LEFT JOIN Inventario i ON i.idProdPK=p.idPK";
    total = Db.count(c, "SELECT COUNT(*)" + from + w, ps);
    pagina = Math.min(pagina, Math.max(1, (total + Web.PAGE_SIZE - 1) / Web.PAGE_SIZE));
    List<Object> p2 = new ArrayList<>(ps);
    p2.add(Web.PAGE_SIZE); p2.add((pagina - 1) * Web.PAGE_SIZE);
    try (PreparedStatement st = c.prepareStatement(
            "SELECT p.idPK, p.nome, ca.tipo, " + Web.QTD + ", " + Web.MIN + ", " + Web.STATUS + ", f.nome, f.contato" + from + w +
            " ORDER BY FIELD(" + Web.STATUS + ",'ESGOTADO','ACABANDO','OK'), p.nome LIMIT ? OFFSET ?")) {
        Db.bind(st, p2);
        try (ResultSet rs = st.executeQuery()) {
            while (rs.next()) {
                String[] r = new String[8];
                for (int i = 0; i < 8; i++) r[i] = rs.getString(i + 1);
                linhas.add(r);
            }
        }
    }
    try (Statement st = c.createStatement(); ResultSet rs = st.executeQuery("SELECT idPK, tipo FROM Categoria ORDER BY tipo")) {
        while (rs.next()) cats.add(new String[]{rs.getString(1), rs.getString(2)});
    }
} catch (SQLException e) {
    application.log("inventario", e);
    Web.flash(session, "erro", "Erro ao carregar o inventário.");
}
String qs = Web.qs("nome", busca, "cat", cat, "status", status, "visao", controle ? "controle" : "");
String retorno = ("pagina=" + pagina + qs);
String titulo = "Inventário", ativo = PAG;
%>
<%@ include file="/WEB-INF/jspf/header.jspf" %>
<h1>Inventário / Estoque</h1>

<div class="card">
  <form method="get" action="<%=PAG%>" class="linha">
    <% if (controle) { %><input type="hidden" name="visao" value="controle"><% } %>
    <label>Produto<input name="nome" value="<%=Web.esc(busca)%>"></label>
    <label>Categoria<select name="cat"><option value="">Todas</option>
      <% for (String[] k : cats) { %><option value="<%=k[0]%>"<%=Web.sel(cat, k[0])%>><%=Web.esc(k[1])%></option><% } %></select></label>
    <label>Status<select name="status"><option value="">Todos</option>
      <option value="OK"<%=Web.sel(status,"OK")%>>OK</option>
      <option value="ACABANDO"<%=Web.sel(status,"ACABANDO")%>>Acabando</option>
      <option value="ESGOTADO"<%=Web.sel(status,"ESGOTADO")%>>Esgotado</option></select></label>
    <button>Buscar</button><a class="btn sec" href="<%=PAG%><%=controle ? "?visao=controle" : ""%>">Limpar</a>
    <% if (controle) { %><a class="btn sec" href="<%=PAG%>">Ver visão completa</a>
    <% } else { %><a class="btn" href="<%=PAG%>?visao=controle">Visão de controle (reposição)</a><% } %>
  </form>
  <% if (controle) { %><p style="color:var(--mut);margin:10px 0 0">Visão de controle: produtos <b>acabando</b> ou <b>esgotados</b>, com o contato do fornecedor.</p><% } %>
</div>

<div class="card tabela">
<table>
  <tr><th>Produto</th><% if (!controle) { %><th>Categoria</th><% } %><th class="num">Qtde</th><% if (!controle) { %><th class="num">Mínimo</th><% } %>
      <th>Status</th><th>Fornecedor</th><th>Contato</th><% if (podeEscrever) { %><th>Ajustar</th><% } %></tr>
<% for (String[] l : linhas) { %>
  <tr>
    <td><%=Web.esc(l[1])%></td><% if (!controle) { %><td><%=Web.esc(l[2])%></td><% } %>
    <td class="num"><%=Web.esc(l[3])%></td><% if (!controle) { %><td class="num"><%=Web.esc(l[4])%></td><% } %>
    <td><%=Web.badge(l[5])%></td><td><%=Web.esc(l[6])%></td><td><%=Web.esc(l[7])%></td>
    <% if (podeEscrever) { %>
    <td class="acoes"><form method="post" action="<%=PAG%>" class="inline"><%=Web.csrfField(session)%>
      <input type="hidden" name="acao" value="atualizar"><input type="hidden" name="id" value="<%=Web.esc(l[0])%>">
      <input type="hidden" name="retorno" value="<%=Web.esc(retorno)%>">
      <input class="peq" type="number" min="0" name="quantidade" value="<%=Web.esc(l[3])%>" aria-label="Quantidade">
      <% if (!controle) { %><input class="peq" type="number" min="0" name="minimo" value="<%=Web.esc(l[4])%>" aria-label="Mínimo"><% } %>
      <button class="mini">Salvar</button></form></td>
    <% } %>
  </tr>
<% } if (linhas.isEmpty()) { %><tr><td colspan="8" class="vazio">Nenhum item encontrado.</td></tr><% } %>
</table>
<%@ include file="/WEB-INF/jspf/paginacao.jspf" %>
</div>
<%@ include file="/WEB-INF/jspf/footer.jspf" %>
