package br.saas.inventario;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.List;

/** Acesso ao MySQL. Configurável por variáveis de ambiente (DB_URL, DB_USER, DB_PASS). */
public final class Db {
    private static final String URL = env("DB_URL",
        "jdbc:mysql://localhost:3306/controle_de_inventario?useUnicode=true&characterEncoding=UTF-8&serverTimezone=UTC");
    private static final String USER = env("DB_USER", "saas");
    private static final String PASS = env("DB_PASS", "saas");

    private Db() {}

    private static String env(String k, String def) {
        String v = System.getenv(k);
        return (v == null || v.isBlank()) ? def : v;
    }

    public static Connection get() throws SQLException {
        try {
            Class.forName("com.mysql.cj.jdbc.Driver");
        } catch (ClassNotFoundException e) {
            throw new SQLException("Driver MySQL ausente", e);
        }
        return DriverManager.getConnection(URL, USER, PASS);
    }

    public static void bind(PreparedStatement ps, List<Object> params) throws SQLException {
        for (int i = 0; i < params.size(); i++) ps.setObject(i + 1, params.get(i));
    }

    public static int count(Connection c, String sql, List<Object> params) throws SQLException {
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            bind(ps, params);
            try (ResultSet rs = ps.executeQuery()) {
                return rs.next() ? rs.getInt(1) : 0;
            }
        }
    }

    /**
     * Define quantidade (e opcionalmente o mínimo) de um produto no Inventario e mantém
     * Produto.qtde sincronizada. Cria a linha de Inventario se ainda não existir.
     */
    public static void ajustarEstoque(Connection c, int idProd, int qtde, Integer minimo) throws SQLException {
        int n;
        String upd = minimo == null
            ? "UPDATE Inventario SET quantidade=? WHERE idProdPK=?"
            : "UPDATE Inventario SET quantidade=?, quantidadeMinima=? WHERE idProdPK=?";
        try (PreparedStatement ps = c.prepareStatement(upd)) {
            ps.setInt(1, qtde);
            if (minimo == null) ps.setInt(2, idProd);
            else { ps.setInt(2, minimo); ps.setInt(3, idProd); }
            n = ps.executeUpdate();
        }
        if (n == 0) {
            try (PreparedStatement ps = c.prepareStatement(
                    "INSERT INTO Inventario (idProdPK, quantidade, quantidadeMinima) VALUES (?,?,?)")) {
                ps.setInt(1, idProd);
                ps.setInt(2, qtde);
                ps.setInt(3, minimo == null ? 5 : minimo);
                ps.executeUpdate();
            }
        }
        try (PreparedStatement ps = c.prepareStatement("UPDATE Produto SET qtde=? WHERE idPK=?")) {
            ps.setInt(1, qtde);
            ps.setInt(2, idProd);
            ps.executeUpdate();
        }
    }
}
