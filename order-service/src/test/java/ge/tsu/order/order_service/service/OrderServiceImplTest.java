package ge.tsu.order.order_service.service;

import ge.tsu.order.order_service.dto.CreateOrderRequest;
import ge.tsu.order.order_service.dto.OrderResponse;
import ge.tsu.order.order_service.entity.Order;
import ge.tsu.order.order_service.entity.OrderStatus;
import ge.tsu.order.order_service.exception.OrderNotFoundException;
import ge.tsu.order.order_service.repository.OrderRepository;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class OrderServiceImplTest {

    @Mock
    private OrderRepository orderRepository;

    @InjectMocks
    private OrderServiceImpl orderService;

    @Test
    void createSavesOrderWithCreatedStatus() {
        when(orderRepository.save(any(Order.class))).thenAnswer(inv -> {
            Order o = inv.getArgument(0);
            o.setId(10L);
            return o;
        });

        OrderResponse response = orderService.create(new CreateOrderRequest("SKU-1", 3));

        assertThat(response.id()).isEqualTo(10L);
        assertThat(response.sku()).isEqualTo("SKU-1");
        assertThat(response.quantity()).isEqualTo(3);
        assertThat(response.status()).isEqualTo(OrderStatus.CREATED);
    }

    @Test
    void findByIdThrowsWhenMissing() {
        when(orderRepository.findById(99L)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> orderService.findById(99L))
                .isInstanceOf(OrderNotFoundException.class)
                .hasMessageContaining("99");
    }
}
