package br.saas.inventario;

import jakarta.servlet.Filter;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.annotation.WebFilter;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;

/** Porta única de entrada: tudo exige sessão autenticada, exceto login, erro e CSS. */
@WebFilter("/*")
public class AuthFilter implements Filter {

    @Override
    public void doFilter(jakarta.servlet.ServletRequest rq, jakarta.servlet.ServletResponse rs, FilterChain chain)
            throws IOException, ServletException {
        HttpServletRequest req = (HttpServletRequest) rq;
        HttpServletResponse res = (HttpServletResponse) rs;
        req.setCharacterEncoding("UTF-8");
        res.setCharacterEncoding("UTF-8");
        res.setHeader("Cache-Control", "no-cache,no-store,must-revalidate");
        res.setHeader("Pragma", "no-cache");
        res.setDateHeader("Expires", 0);
        res.setHeader("X-Content-Type-Options", "nosniff");
        res.setHeader("X-Frame-Options", "DENY");

        String p = req.getServletPath();
        boolean publico = p.isEmpty() || p.equals("/") || p.equals("/index.jsp") || p.equals("/login.jsp")
                || p.equals("/erro.jsp") || p.startsWith("/css/");
        if (publico || Auth.validar(req)) {
            chain.doFilter(rq, rs);
        } else {
            res.sendRedirect(req.getContextPath() + "/index.jsp?erro=sessao");
        }
    }
}
