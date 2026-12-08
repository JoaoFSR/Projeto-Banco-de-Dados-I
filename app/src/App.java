import java.sql.*;
import java.util.Scanner;

public class App {

    static Connection con;
    static Scanner sc = new Scanner(System.in);

    public static void main(String[] args) throws SQLException {
        con = DriverManager.getConnection("jdbc:postgresql://localhost:5432/reservas", "app_reservas", "app123");

        while (true) {
            System.out.println();
            System.out.println("1 - Agenda da sala no dia");
            System.out.println("2 - Criar reserva");
            System.out.println("3 - Cancelar reserva");
            System.out.println("4 - Ocupacao do mes");
            System.out.println("0 - Sair");
            String op = ler("Opcao: ");

            try {
                if (op.equals("1")) agenda();
                else if (op.equals("2")) criar();
                else if (op.equals("3")) cancelar();
                else if (op.equals("4")) ocupacao();
                else if (op.equals("0")) break;
            } catch (SQLException e) {
                // mostra a mensagem que veio do banco
                System.out.println(e.getMessage().split("\n")[0]);
            }
        }
        con.close();
    }

    static void agenda() throws SQLException {
        PreparedStatement ps = con.prepareStatement(
            "SELECT reserva_id, inicio::time, fim::time, usuario FROM v_agenda_dia " +
            "WHERE sala_id = ? AND dia = ?::date ORDER BY inicio");
        ps.setInt(1, Integer.parseInt(ler("Sala: ")));
        ps.setString(2, ler("Dia (aaaa-mm-dd): "));
        ResultSet rs = ps.executeQuery();
        while (rs.next()) {
            System.out.println(rs.getInt(1) + " | " + rs.getString(2) + " - " + rs.getString(3) + " | " + rs.getString(4));
        }
    }

    static void criar() throws SQLException {
        PreparedStatement ps = con.prepareStatement(
            "SELECT criar_reserva(?, ?, ?::timestamptz, ?::timestamptz, ?)");
        ps.setInt(1, Integer.parseInt(ler("Usuario: ")));
        ps.setInt(2, Integer.parseInt(ler("Sala: ")));
        ps.setString(3, ler("Inicio (aaaa-mm-dd hh:mm): "));
        ps.setString(4, ler("Fim (aaaa-mm-dd hh:mm): "));
        ps.setInt(5, Integer.parseInt(ler("Pessoas: ")));
        ResultSet rs = ps.executeQuery();
        rs.next();
        System.out.println("Reserva criada: " + rs.getInt(1));
    }

    static void cancelar() throws SQLException {
        PreparedStatement ps = con.prepareStatement("SELECT cancelar_reserva(?)");
        ps.setInt(1, Integer.parseInt(ler("Reserva: ")));
        ps.executeQuery();
        System.out.println("Reserva cancelada.");
    }

    static void ocupacao() throws SQLException {
        PreparedStatement ps = con.prepareStatement(
            "SELECT sala, qtd_reservas, taxa FROM mv_ocupacao_mensal " +
            "WHERE mes = (? || '-01')::date ORDER BY taxa DESC");
        ps.setString(1, ler("Mes (aaaa-mm): "));
        ResultSet rs = ps.executeQuery();
        while (rs.next()) {
            System.out.println(rs.getString(1) + " | " + rs.getInt(2) + " reservas | " + rs.getDouble(3) + "%");
        }
    }

    static String ler(String msg) {
        System.out.print(msg);
        return sc.nextLine();
    }
}
