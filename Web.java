package br.saas.inventario;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpSession;
import java.math.BigDecimal;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.sql.SQLException;
import java.text.NumberFormat;
import java.util.Locale;
import java.util.Set;

/** Utilidades de apresentação, formulários, CSRF e mensagens. */
public final class Web {
    public static final int PAGE_SIZE = 20;

    /** Expressões SQL de status (tabelas: Produto p, Inventario i via LEFT JOIN). */
    public static final String QTD = "COALESCE(i.quantidade,0)";
    public static final String MIN = "COALESCE(i.quantidadeMinima,5)";
    public static final String STATUS = "CASE WHEN " + QTD + "=0 THEN 'ESGOTADO' WHEN " + QTD + "<=" + MIN
            + " THEN 'ACABANDO' ELSE 'OK' END";

    private static final Set<String> DESTINOS = Set.of("home.jsp", "fornecedores.jsp", "inventario.jsp",
            "produtos.jsp", "categorias.jsp");

    private Web() {}

    public static String esc(Object o) {
        if (o == null) return "";
        String s = o.toString();
        StringBuilder b = new StringBuilder(s.length() + 8);
        for (int i = 0; i < s.length(); i++) {
            char ch = s.charAt(i);
            switch (ch) {
                case '&' -> b.append("&amp;");
                case '<' -> b.append("&lt;");
                case '>' -> b.append("&gt;");
                case '"' -> b.append("&quot;");
                case '\'' -> b.append("&#39;");
                default -> b.append(ch);
            }
        }
        return b.toString();
    }

    public static String url(String s) {
        return URLEncoder.encode(s == null ? "" : s, StandardCharsets.UTF_8);
    }

    /** Parâmetro "aparado"; nunca nulo. */
    public static String p(HttpServletRequest r, String nome) {
        String v = r.getParameter(nome);
        return v == null ? "" : v.trim();
    }

    public static int toInt(String s, int def) {
        try { return Integer.parseInt(s.trim()); } catch (Exception e) { return def; }
    }

    public static BigDecimal toDec(String s) {
        try { return new BigDecimal(s.trim().replace(',', '.')); } catch (Exception e) { return null; }
    }

    public static String money(Object v) {
        try {
            return NumberFormat.getCurrencyInstance(Locale.forLanguageTag("pt-BR")).format(new BigDecimal(v.toString()));
        } catch (Exception e) { return esc(v); }
    }

    public static String sel(Object a, Object b) {
        return a != null && a.toString().equals(String.valueOf(b)) ? " selected" : "";
    }

    /** Monta "&k1=v1&k2=v2" ignorando valores vazios (para paginação/filtros). */
    public static String qs(String... kv) {
        StringBuilder b = new StringBuilder();
        for (int i = 0; i + 1 < kv.length; i += 2)
            if (kv[i + 1] != null && !kv[i + 1].isEmpty()) b.append('&').append(kv[i]).append('=').append(url(kv[i + 1]));
        return b.toString();
    }

    public static String badge(String status) {
        return switch (status) {
            case "ESGOTADO" -> "<span class='badge esgotado'>Esgotado</span>";
            case "ACABANDO" -> "<span class='badge acabando'>Acabando</span>";
            default -> "<span class='badge ok'>OK</span>";
        };
    }

    /** Só permite voltar para páginas conhecidas (evita open redirect). */
    public static String back(String destino, String padrao) {
        return destino != null && DESTINOS.contains(destino) ? destino : padrao;
    }

    // ---- CSRF ----
    public static String csrf(HttpSession s) {
        String t = (String) s.getAttribute("csrf");
        if (t == null) { t = Auth.novoToken(); s.setAttribute("csrf", t); }
        return t;
    }

    public static String csrfField(HttpSession s) {
        return "<input type='hidden' name='_csrf' value='" + csrf(s) + "'>";
    }

    public static boolean csrfOk(HttpServletRequest r) {
        HttpSession s = r.getSession(false);
        String t = s == null ? null : (String) s.getAttribute("csrf");
        return t != null && t.equals(r.getParameter("_csrf"));
    }

    // ---- Mensagens (flash) ----
    public static void flash(HttpSession s, String tipo, String msg) {
        s.setAttribute("flashTipo", tipo);
        s.setAttribute("flashMsg", msg);
    }

    public static String msgErro(SQLException e) {
        return switch (e.getErrorCode()) {
            case 1451 -> "Não é possível excluir: existem registros vinculados (ex.: produtos).";
            case 1062 -> "Já existe um registro com essa chave (ex.: CNPJ repetido).";
            case 1452 -> "Categoria ou fornecedor inválido.";
            default -> "Erro ao acessar o banco de dados.";
        };
    }

    public static boolean cnpjValido(String s) {
        return s.matches("\\d{2}\\.\\d{3}\\.\\d{3}/\\d{4}-\\d{2}");
    }
}
