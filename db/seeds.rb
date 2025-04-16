# This file should ensure the existence of records required to run the application in every environment (production,
# development, test). The code here should be idempotent so that it can be executed at any point in every environment.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).
#
# Example:
#
#   ["Action", "Comedy", "Drama", "Horror"].each do |genre_name|
#     MovieGenre.find_or_create_by!(name: genre_name)
#   end

lorems = [
  "Nunc in est suscipit, ullamcorper magna a, dictum risus. Orci varius natoque penatibus et magnis dis parturient montes, nascetur ridiculus mus. Duis sit amet leo sed tortor rutrum convallis rhoncus vel lacus. Fusce sit amet purus tortor. Aenean mollis dapibus ligula, ultricies sodales enim consequat nec. Mauris dictum lectus vitae enim hendrerit lacinia. Donec ornare odio ac cursus viverra. Maecenas eget lacus in velit maximus interdum. Nam gravida est et tellus auctor, non sagittis risus facilisis. Vestibulum porta, ligula non finibus feugiat, odio diam scelerisque sapien, et ultrices neque felis sagittis lectus.",
  "Phasellus convallis felis felis, in sollicitudin justo dictum sit amet. Cras ut risus faucibus nibh sodales elementum. Nam pharetra scelerisque nisl non laoreet. Suspendisse potenti. Phasellus ut nisl porta, vehicula felis quis, mollis lacus. Fusce posuere odio eget ante euismod, ac hendrerit urna dictum. In quis gravida lorem, vitae blandit risus. Aenean feugiat sollicitudin massa consequat fringilla. Suspendisse sit amet velit condimentum, convallis turpis sed, consequat nisi. Aenean erat tellus, tempor nec lectus ac, hendrerit pellentesque sapien. Mauris et nisi leo. Sed lorem purus, auctor quis gravida eget, finibus et urna.",
  "Ut et placerat ligula. Quisque et imperdiet nunc. Mauris sit amet consectetur magna, id ornare felis. Nullam a efficitur dui. Morbi luctus pretium lectus sed vehicula. Aliquam a turpis sollicitudin, dapibus mauris a, imperdiet nisl. Integer efficitur auctor quam sed accumsan. Lorem ipsum dolor sit amet, consectetur adipiscing elit. Praesent accumsan, est ac aliquet dictum, tellus nulla varius purus, sed mattis orci ante sit amet ante.",
  "Vestibulum maximus, nibh condimentum vulputate maximus, orci est commodo dolor, ut luctus odio nunc quis est. Integer sapien metus, blandit at velit at, vestibulum facilisis dolor. Fusce tempor urna vitae euismod condimentum. Maecenas eu hendrerit purus. Proin porttitor elit velit, rhoncus auctor dui porttitor euismod. Vestibulum mattis malesuada neque, id dictum velit convallis pretium. In pulvinar bibendum nisi, a suscipit orci hendrerit sit amet. Sed tristique sed orci eget scelerisque. Donec mollis metus et sollicitudin placerat. Duis purus turpis, volutpat a sollicitudin eget, maximus at nunc. Nulla dapibus tellus ac libero aliquam, eu dignissim ipsum faucibus.",
  "In lobortis turpis ac semper posuere. Nam sapien orci, ullamcorper eu nisi eget, elementum sagittis ante. Phasellus ac est massa. Nunc porttitor dapibus eros, ut interdum leo feugiat aliquet. Integer sed libero consectetur, vestibulum lacus at, porta enim. Sed vestibulum eros et mollis gravida. Sed et nisi a nulla pulvinar facilisis. Duis a eros tincidunt, pellentesque orci non, blandit nulla. Pellentesque pharetra cursus justo. Sed quis tincidunt sem, et elementum ex. Donec efficitur sem mauris, convallis facilisis dui posuere quis. Donec ultrices tortor a arcu aliquam tristique. Maecenas tincidunt efficitur risus, eu ullamcorper nunc facilisis sit amet. Pellentesque non tincidunt metus. Integer varius felis id metus pharetra fringilla.",
  "Phasellus mattis eu sapien nec ornare. Praesent mi nisi, laoreet eget felis non, posuere egestas augue. Nam efficitur tortor sit amet metus tempor, ac finibus lorem varius. Cras dapibus lorem mattis elit dictum posuere. Sed luctus erat tincidunt nunc molestie, eu cursus purus hendrerit. Vestibulum ante ipsum primis in faucibus orci luctus et ultrices posuere cubilia curae; Vivamus dignissim elementum tempus. Aenean sagittis enim at turpis luctus placerat non ut orci. Praesent imperdiet nec ipsum eu eleifend. Vestibulum ante ipsum primis in faucibus orci luctus et ultrices posuere cubilia curae; Nulla in tristique nunc, eu vulputate nulla. Vestibulum ultricies nulla ligula, sed sollicitudin purus condimentum eu. In blandit id ex id lacinia.",
  "Nunc in dui aliquam, laoreet nisi vel, tincidunt augue. Nam facilisis mattis purus, a finibus est mattis aliquam. Vivamus nec blandit elit. In eu diam scelerisque, dapibus turpis eget, tempus massa. Nam arcu arcu, auctor vel ultricies nec, rhoncus eu massa. Mauris id urna venenatis, ullamcorper leo eu, ultricies turpis. Mauris eleifend, massa sit amet accumsan iaculis, quam elit molestie mi, vitae pharetra orci lectus pharetra lacus. Morbi nec lectus sit amet tellus hendrerit tincidunt.",
  "Aliquam erat volutpat. Pellentesque sit amet libero vehicula, rhoncus massa at, ultrices justo. Nunc tempus magna ut euismod porta. Vivamus pretium lectus enim, vel rutrum odio hendrerit a. Suspendisse aliquam elementum condimentum. Fusce lobortis mauris aliquet justo egestas porttitor. Vivamus molestie dui a porttitor euismod. Sed neque velit, convallis pharetra accumsan sed, feugiat ac tortor. Morbi aliquet semper leo in lobortis. Donec eu tincidunt ligula. Quisque eget mattis mauris. Praesent pellentesque auctor nibh quis varius. Proin at congue tortor. Nulla cursus odio diam, vel pharetra ex convallis id. Etiam cursus sagittis mauris, non ultrices diam fermentum ac. Proin porta odio et ex hendrerit, ut aliquet tellus maximus.",
  "Ut sapien sapien, iaculis nec ullamcorper eu, interdum efficitur nisl. Donec vel finibus est. Sed vel tortor quis sem accumsan vestibulum eleifend et ante. Curabitur sapien neque, auctor ut placerat quis, lobortis a ante. Sed sed semper libero. Donec consectetur lobortis ante sit amet pulvinar. Curabitur in tristique ante, non mollis arcu.",
  "Vivamus ullamcorper nunc a sem tincidunt ullamcorper. Vivamus bibendum dolor tortor, tristique venenatis massa molestie sit amet. Donec tincidunt tincidunt tempus. Mauris hendrerit ex non eros sollicitudin, ac tincidunt nisl gravida. Suspendisse ultricies ante tellus, non feugiat risus bibendum et. In nisl ligula, gravida ut sapien in, venenatis suscipit purus. Nunc fringilla leo a malesuada maximus.",
]

[
  "Ruby Developer",
  "Delivery Driver",
  "Fighter Pilot",
].each do |name|
    JobListing.find_or_create_by!({
      name: name,
      description: lorems.sample,
    })
end

%w(
alice
bob
carol
).each do |username|
    User.find_or_create_by!(username: username)
  end
