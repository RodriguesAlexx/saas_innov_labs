package br.saas.inventario;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpSession;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.HexFormat;

/**
 * Autenticação, autorização e controle de sessão.
 *
 * Evolução de login.jsp / autorizo.jsp: o "tokenVigente" fica no banco (autenticacaoMais) e
 * precisa ser igual ao token guardado na sessão HTTP a cada requisição. Um novo login do mesmo
 * usuário substitui o token e derruba a sessão anterior; logout zera o token.
 */
public final class Auth {
    public static final String S_TOKEN = "autorizacao";
    public static final String S_USER = "usuario";
    public static final String S_PERFIL = "perfil";
    private static final SecureRandom RND = new SecureRandom();

    private Auth() {}

    public static String sha256(String salt, String senha) {
        try {
            MessageDigest md = MessageDigest.getInstance("SHA-256");
            return HexFormat.of().formatHex(md.digest((salt + senha).getBytes(StandardCharsets.UTF_8)));
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    public static String novoToken() {
        byte[] b = new byte[32];
        RND.nextBytes(b);
        return HexFormat.of().formatHex(b);
    }

    /** Valida credenciais; se OK, cria NOVA sessão (anti session-fixation) e grava o token no banco. */
    public static boolean login(HttpServletRequest req, String user, String pass) throws SQLException {
        if (user == null || pass == null || user.isBlank() || pass.isEmpty()) return false;
        String perfil;
        try (Connection c = Db.get();
             PreparedStatement ps = c.prepareStatement(
                 "SELECT senha, salt, perfil FROM autenticacaoMais WHERE usuario = ?")) {
            ps.setString(1, user);
            try (ResultSet rs = ps.executeQuery()) {
                if (!rs.next()) {
                    sha256("00000000000000000000000000000000", pass); // iguala o tempo de resposta
                    return false;
                }
                byte[] esperado = rs.getString(1).getBytes(StandardCharsets.UTF_8);
                byte[] obtido = sha256(rs.getString(2), pass).getBytes(StandardCharsets.UTF_8);
                if (!MessageDigest.isEqual(esperado, obtido)) return false;
                perfil = rs.getString(3);
            }

            HttpSession velha = req.getSession(false);
            if (velha != null) velha.invalidate();
            HttpSession s = req.getSession(true);
            String token = novoToken();

            try (PreparedStatement up = c.prepareStatement(
                    "UPDATE autenticacaoMais SET tokenVigente=?, sessaoUltima=?, dataHoraUltimaAutorizacao=NOW() WHERE usuario=?")) {
                up.setString(1, token);
                up.setString(2, s.getId());
                up.setString(3, user);
                up.executeUpdate();
            }
            s.setAttribute(S_TOKEN, token);
            s.setAttribute(S_USER, user);
            s.setAttribute(S_PERFIL, perfil);
            s.setMaxInactiveInterval(30 * 60);
            return true;
        }
    }

    /** Sessão válida? Compara o token da sessão com o vigente no banco (e atualiza o perfil). */
    public static boolean validar(HttpServletRequest req) {
        HttpSession s = req.getSession(false);
        if (s == null) return false;
        String token = (String) s.getAttribute(S_TOKEN);
        String user = (String) s.getAttribute(S_USER);
        if (token == null || user == null) return false;
        try (Connection c = Db.get();
             PreparedStatement ps = c.prepareStatement(
                 "SELECT tokenVigente, perfil FROM autenticacaoMais WHERE usuario = ?")) {
            ps.setString(1, user);
            try (ResultSet rs = ps.executeQuery()) {
                if (rs.next() && token.equals(rs.getString(1))) {
                    s.setAttribute(S_PERFIL, rs.getString(2));
                    return true;
                }
            }
        } catch (SQLException e) {
            return false;
        }
        return false;
    }

    public static void logout(HttpServletRequest req) {
        HttpSession s = req.getSession(false);
        if (s == null) return;
        String user = (String) s.getAttribute(S_USER);
        String token = (String) s.getAttribute(S_TOKEN);
        if (user != null && token != null) {
            try (Connection c = Db.get();
                 PreparedStatement ps = c.prepareStatement(
                     "UPDATE autenticacaoMais SET tokenVigente=NULL WHERE usuario=? AND tokenVigente=?")) {
                ps.setString(1, user);
                ps.setString(2, token);
                ps.executeUpdate();
            } catch (SQLException ignored) { }
        }
        s.invalidate();
    }

    /**
     * Autorização por perfil.
     *   ADMIN    -> "write" e "delete"
     *   OPERADOR -> "write"
     *   CONSULTA -> somente leitura
     */
    public static boolean can(HttpSession s, String acao) {
        String p = s == null ? null : (String) s.getAttribute(S_PERFIL);
        if (p == null) return false;
        if ("ADMIN".equals(p)) return true;
        return "OPERADOR".equals(p) && "write".equals(acao);
    }
}
