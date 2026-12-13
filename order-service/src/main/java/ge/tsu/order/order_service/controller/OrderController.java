package ge.tsu.order.order_service.controller;

import ge.tsu.order.order_service.dto.ApiResponse;
import ge.tsu.order.order_service.dto.CreateOrderRequest;
import ge.tsu.order.order_service.dto.OrderResponse;
import ge.tsu.order.order_service.service.OrderService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/orders")
@RequiredArgsConstructor
public class OrderController {

    private final OrderService orderService;

    @GetMapping
    public ApiResponse<List<OrderResponse>> getAll() {
        return ApiResponse.of(orderService.findAll());
    }

    @GetMapping("/{id}")
    public ApiResponse<OrderResponse> getById(@PathVariable Long id) {
        return ApiResponse.of(orderService.findById(id));
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public ApiResponse<OrderResponse> create(@Valid @RequestBody CreateOrderRequest request) {
        return ApiResponse.of(orderService.create(request));
    }
}
