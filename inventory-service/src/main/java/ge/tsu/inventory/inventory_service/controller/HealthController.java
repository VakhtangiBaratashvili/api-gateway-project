package ge.tsu.inventory.inventory_service.controller;

import ge.tsu.inventory.inventory_service.dto.ApiResponse;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.Map;

@RestController
public class HealthController {

    @GetMapping("/health")
    public Map<String, Object> health() {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("service", ApiResponse.SERVICE_NAME);
        body.put("status", "UP");
        body.put("time", Instant.now().toString());
        return body;
    }
}
