#include "rclcpp/rclcpp.hpp"
#include "rclcpp/qos_event.hpp"
#include "std_msgs/msg/string.hpp"

void on_msg(std::shared_ptr<std_msgs::msg::String> msg) { (void)msg; }

int main(int argc, char ** argv) {
  rclcpp::init(argc, argv);
  rclcpp::experimental::executors::EventsExecutor exec;
  return 0;
}
