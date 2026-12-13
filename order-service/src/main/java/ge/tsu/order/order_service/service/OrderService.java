package ge.tsu.order.order_service.service;

import ge.tsu.order.order_service.dto.CreateOrderRequest;
import ge.tsu.order.order_service.dto.OrderResponse;

import java.util.List;

public interface OrderService {

    List<OrderResponse> findAll();

    OrderResponse findById(Long id);

    OrderResponse create(CreateOrderRequest request);
}
