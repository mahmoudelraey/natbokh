package sa.natbokh.api;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.scheduling.annotation.EnableScheduling;

@SpringBootApplication
@EnableScheduling // settings are re-read from the database every 30 seconds
public class NatbokhApiApplication {

    public static void main(String[] args) {
        SpringApplication.run(NatbokhApiApplication.class, args);
    }
}
