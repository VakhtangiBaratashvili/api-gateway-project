package ge.tsu.order.order_service.config;

import ge.tsu.order.order_service.entity.Order;
import ge.tsu.order.order_service.repository.OrderRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.CommandLineRunner;
import org.springframework.stereotype.Component;

import java.util.List;

/** Seeds a couple of demo orders into the in-memory database on startup. */
@Component
@RequiredArgsConstructor
public class DataInitializer implements CommandLineRunner {

    private final OrderRepository orderRepository;

    @Override
    public void run(String... args) {
        if (orderRepository.count() == 0) {
            orderRepository.saveAll(List.of(
                    new Order("SKU-1001", 2),
                    new Order("SKU-1002", 1)));
        }
    }
}
