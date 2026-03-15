# Dataset Schema Reference

## Source
[Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce)

## Tables

### `olist_customers_dataset`
| Column | Type | Description |
|--------|------|-------------|
| customer_id | VARCHAR | Unique customer identifier (per order) |
| customer_unique_id | VARCHAR | Deduplicated customer identifier (use this for repeat analysis) |
| customer_zip_code_prefix | VARCHAR | First 5 digits of customer zip |
| customer_city | VARCHAR | City name |
| customer_state | VARCHAR | State abbreviation |

### `olist_orders_dataset`
| Column | Type | Description |
|--------|------|-------------|
| order_id | VARCHAR | Unique order identifier |
| customer_id | VARCHAR | FK to customers |
| order_status | VARCHAR | delivered, shipped, canceled, etc. |
| order_purchase_timestamp | TIMESTAMP | When the customer placed the order |
| order_approved_at | TIMESTAMP | When payment was approved |
| order_delivered_carrier_date | TIMESTAMP | When handed to carrier |
| order_delivered_customer_date | TIMESTAMP | When customer received it |
| order_estimated_delivery_date | TIMESTAMP | Estimated delivery at purchase time |

### `olist_order_items_dataset`
| Column | Type | Description |
|--------|------|-------------|
| order_id | VARCHAR | FK to orders |
| order_item_id | INTEGER | Sequential item number within order |
| product_id | VARCHAR | FK to products |
| seller_id | VARCHAR | FK to sellers |
| shipping_limit_date | TIMESTAMP | Seller shipping deadline |
| price | DECIMAL | Item price |
| freight_value | DECIMAL | Shipping cost for this item |

### `olist_order_payments_dataset`
| Column | Type | Description |
|--------|------|-------------|
| order_id | VARCHAR | FK to orders |
| payment_sequential | INTEGER | Payment sequence (some orders split payments) |
| payment_type | VARCHAR | credit_card, boleto, voucher, debit_card |
| payment_installments | INTEGER | Number of installments chosen |
| payment_value | DECIMAL | Amount paid in this transaction |

### `olist_order_reviews_dataset`
| Column | Type | Description |
|--------|------|-------------|
| review_id | VARCHAR | Unique review identifier |
| order_id | VARCHAR | FK to orders |
| review_score | INTEGER | 1-5 star rating |
| review_comment_title | VARCHAR | Optional title |
| review_comment_message | VARCHAR | Optional comment body |
| review_creation_date | TIMESTAMP | When review was submitted |
| review_answer_timestamp | TIMESTAMP | When review was posted |

### `olist_products_dataset`
| Column | Type | Description |
|--------|------|-------------|
| product_id | VARCHAR | Unique product identifier |
| product_category_name | VARCHAR | Category (in Portuguese) |
| product_name_lenght | INTEGER | Character count of product name |
| product_description_lenght | INTEGER | Character count of description |
| product_photos_qty | INTEGER | Number of product photos |
| product_weight_g | INTEGER | Weight in grams |
| product_length_cm | INTEGER | Length in cm |
| product_height_cm | INTEGER | Height in cm |
| product_width_cm | INTEGER | Width in cm |

### `olist_sellers_dataset`
| Column | Type | Description |
|--------|------|-------------|
| seller_id | VARCHAR | Unique seller identifier |
| seller_zip_code_prefix | VARCHAR | First 5 digits of seller zip |
| seller_city | VARCHAR | City name |
| seller_state | VARCHAR | State abbreviation |

### `product_category_name_translation`
| Column | Type | Description |
|--------|------|-------------|
| product_category_name | VARCHAR | Original Portuguese name |
| product_category_name_english | VARCHAR | English translation |
