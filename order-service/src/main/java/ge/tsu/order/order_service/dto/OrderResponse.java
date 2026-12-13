package ge.tsu.order.order_service.dto;

import ge.tsu.order.order_service.entity.Order;
import ge.tsu.order.order_service.entity.OrderStatus;

import java.time.Instant;

public record OrderResponse(Long id, String sku, int quantity, OrderStatus status, Instant createdAt) {

    public static OrderResponse from(Order order) {
        return new OrderResponse(order.getId(), order.getSku(), order.getQuantity(),
                order.getStatus(), order.getCreatedAt());
    }
}
