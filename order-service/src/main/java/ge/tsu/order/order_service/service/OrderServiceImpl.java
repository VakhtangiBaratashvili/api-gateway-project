package ge.tsu.order.order_service.service;

import ge.tsu.order.order_service.dto.CreateOrderRequest;
import ge.tsu.order.order_service.dto.OrderResponse;
import ge.tsu.order.order_service.entity.Order;
import ge.tsu.order.order_service.exception.OrderNotFoundException;
import ge.tsu.order.order_service.repository.OrderRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

@Service
@RequiredArgsConstructor
@Transactional(readOnly = true)
public class OrderServiceImpl implements OrderService {

    private final OrderRepository orderRepository;

    @Override
    public List<OrderResponse> findAll() {
        return orderRepository.findAll(Sort.by("id")).stream()
                .map(OrderResponse::from)
                .toList();
    }

    @Override
    public OrderResponse findById(Long id) {
        return orderRepository.findById(id)
                .map(OrderResponse::from)
                .orElseThrow(() -> new OrderNotFoundException(id));
    }

    @Override
    @Transactional
    public OrderResponse create(CreateOrderRequest request) {
        Order saved = orderRepository.save(new Order(request.sku(), request.quantity()));
        return OrderResponse.from(saved);
    }
}
