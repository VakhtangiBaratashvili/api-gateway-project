package ge.tsu.order.order_service.dto;

/**
 * Envelope for every response. "service" names the backend that answered, so routing
 * through the API gateway can be verified from the response body alone.
 */
public record ApiResponse<T>(String service, T data) {

    public static final String SERVICE_NAME = "order-service";

    public static <T> ApiResponse<T> of(T data) {
        return new ApiResponse<>(SERVICE_NAME, data);
    }
}
