CREATE TABLE products (
    product_id SERIAL PRIMARY KEY,
    name VARCHAR(50) NOT NULL,
    price NUMERIC(10,2) NOT NULL,
    stock INT NOT NULL
);

CREATE TABLE orders (
    order_id SERIAL PRIMARY KEY,
    product_id INT REFERENCES products(product_id),
    quantity INT NOT NULL,
    total_amount NUMERIC(10,2)
);


INSERT INTO products (name, price, stock) VALUES
('Laptop Dell', 1200.00, 50),
('Chuột Logitech', 25.00, 100);


CREATE TABLE order_log (
    log_id SERIAL PRIMARY KEY,
    order_id INT,
    action_time TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Tạo function đặt hàng (sử dụng PL/pgSQL)
CREATE OR REPLACE FUNCTION place_order(p_product_id INT, p_quantity INT)
RETURNS TEXT AS $$
DECLARE
    current_stock INT;
    product_price NUMERIC(10,2);
    v_total_amount NUMERIC(10,2);
    new_order_id INT;
BEGIN
    -- 1. Bắt đầu giao dịch ngầm (BEGIN)

    -- Khóa hàng (row lock) để ngăn các giao dịch khác thay đổi stock cùng lúc
    SELECT stock, price INTO current_stock, product_price 
    FROM products WHERE product_id = p_product_id FOR UPDATE;

    -- Kiểm tra xem sản phẩm có tồn tại và đủ số lượng không
    IF NOT FOUND THEN
        RETURN 'Error: Product not found.';
    END IF;

    -- Kiểm tra: Nếu số lượng đặt hàng vượt quá tồn kho
    IF p_quantity > current_stock THEN
        -- 4. Nếu không đủ, ROLLBACK (không cần ghi rõ, RETURN sẽ tự động ROLLBACK nếu không có COMMIT)
        RETURN 'Error: Insufficient stock. Available: ' || current_stock;
    END IF;

    -- 2. Thêm đơn hàng vào orders
    v_total_amount := product_price * p_quantity;
    
    INSERT INTO orders (product_id, quantity, total_amount)
    VALUES (p_product_id, p_quantity, v_total_amount)
    RETURNING order_id INTO new_order_id;

    -- 3. Giảm stock trong products
    UPDATE products
    SET stock = stock - p_quantity
    WHERE product_id = p_product_id;

    -- 4. Ghi log vào order_log
    INSERT INTO order_log (order_id)
    VALUES (new_order_id);

    -- 5. Hoàn tất giao dịch (COMMIT)
    RETURN 'Order successfully placed. Order ID: ' || new_order_id;
END;
$$ LANGUAGE plpgsql;