package ge.tsu.inventory.inventory_service.dto;

import java.util.Map;

public record ErrorResponse(String service, int status, String error, Map<String, String> fields) {

    public static ErrorResponse of(int status, String error) {
        return new ErrorResponse(ApiResponse.SERVICE_NAME, status, error, Map.of());
    }

    public static ErrorResponse of(int status, String error, Map<String, String> fields) {
        return new ErrorResponse(ApiResponse.SERVICE_NAME, status, error, fields);
    }
}
