package ge.tsu.inventory.inventory_service.config;

import org.h2.tools.Server;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

import java.sql.SQLException;

/**
 * Starts an H2 TCP server inside the application so a database tool (IntelliJ Database panel)
 * can open the in-memory database while the service runs locally:
 *   jdbc:h2:tcp://localhost:${app.h2.tcp.port}/mem:<db-name>   user: sa, empty password
 * Without -tcpAllowOthers the server only accepts connections from localhost.
 * Disabled in Docker (H2_TCP_ENABLED=false) so the database is never reachable from outside.
 */
@Configuration
@ConditionalOnProperty(name = "app.h2.tcp.enabled", havingValue = "true")
public class H2ServerConfig {

    @Bean(initMethod = "start", destroyMethod = "stop")
    public Server h2TcpServer(@Value("${app.h2.tcp.port}") String port) throws SQLException {
        return Server.createTcpServer("-tcp", "-tcpPort", port);
    }
}
