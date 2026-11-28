<%@ page contentType="text/html;charset=utf-8" pageEncoding="utf-8" %>
<%@ page import="br.saas.inventario.*" %>
<%
if (Auth.validar(request)) { response.sendRedirect("home.jsp"); return; }
String erro = request.getParameter("erro");
String msg = null;
if ("1".equals(erro)) msg = "Usuário ou senha inválidos.";
else if ("sessao".equals(erro)) msg = "Sessão expirada ou encerrada. Entre novamente.";
else if ("2".equals(erro)) msg = "Serviço indisponível. Tente novamente.";
HttpSession ses0 = request.getSession(true);
%>
<!DOCTYPE html>
<html lang="pt-BR">
<head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Entrar · Inventário</title>
<link rel="stylesheet" href="<%=request.getContextPath()%>/css/style.css"></head>
<body>
<form class="card login" action="login.jsp" method="post">
  <h1>📦 Inventário</h1>
  <% if (msg != null) { %><div class="flash erro"><%=Web.esc(msg)%></div><% } %>
  <input type="hidden" name="acao" value="entrar">
  <label>Usuário<input type="text" name="user" autocomplete="username" required autofocus></label>
  <label>Senha<input type="password" name="password" autocomplete="current-password" required></label>
  <button type="submit" style="width:100%">Entrar</button>
</form>
</body>
</html>
