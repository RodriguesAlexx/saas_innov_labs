<%@ page contentType="text/html;charset=utf-8" pageEncoding="utf-8" isErrorPage="true" %>
<% response.setStatus(500); if (exception != null) application.log("erro nao tratado", exception); %>
<!DOCTYPE html><html lang="pt-BR"><head><meta charset="utf-8"><title>Erro</title>
<link rel="stylesheet" href="<%=request.getContextPath()%>/css/style.css"></head>
<body><main><div class="card"><h1>Algo deu errado</h1>
<p>Não foi possível concluir a operação. <a href="home.jsp">Voltar para a Home</a></p></div></main></body></html>
