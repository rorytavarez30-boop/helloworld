package com.example.helloworld;

import java.util.LinkedHashMap;
import java.util.Map;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class HelloController {

    private final JdbcTemplate jdbc;

    public HelloController(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    /** Plain hello world. */
    @GetMapping("/")
    public String hello() {
        return "Hello World from Spring Boot!";
    }

    /** Proves the app is connected to MySQL: records a visit and reads it back. */
    @GetMapping("/db")
    public Map<String, Object> db() {
        jdbc.update("INSERT INTO visits (visited_at) VALUES (NOW())");
        Map<String, Object> result = new LinkedHashMap<>();
        result.put("message", "Hello World! Connected to MySQL.");
        result.put("database", jdbc.queryForObject("SELECT DATABASE()", String.class));
        result.put("mysqlVersion", jdbc.queryForObject("SELECT VERSION()", String.class));
        result.put("totalVisits", jdbc.queryForObject("SELECT COUNT(*) FROM visits", Long.class));
        return result;
    }
}
