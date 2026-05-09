#include "rclcpp/rclcpp.hpp"
#include "geometry_msgs/msg/twist.hpp"

class TeleopNode : public rclcpp::Node {
  rclcpp::Publisher<geometry_msgs::msg::Twist>::SharedPtr pub_;
public:
  TeleopNode() : Node("teleop") {
    pub_ = create_publisher<geometry_msgs::msg::Twist>("cmd_vel", 10);
  }
};
