<%@ page contentType="text/html;charset=utf-8" pageEncoding="utf-8" %>
<%@ page import="br.saas.inventario.*" %>
<%
// Processa ENTRAR e SAIR (somente POST). Nunca renderiza HTML.
if (!"POST".equals(request.getMethod())) { response.sendRedirect("index.jsp"); return; }
String acao = Web.p(request, "acao");

if ("sair".equals(acao)) {
    if (Web.csrfOk(request)) Auth.logout(request);
    response.sendRedirect("index.jsp");
    return;
}
try {
    if (Auth.login(request, request.getParameter("user"), request.getParameter("password"))) {
        response.sendRedirect("home.jsp");
    } else {
        response.sendRedirect("index.jsp?erro=1");
    }
} catch (Exception e) {
    application.log("falha no login", e);
    response.sendRedirect("index.jsp?erro=2");
}
%>
