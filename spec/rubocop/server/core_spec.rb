# frozen_string_literal: true

RSpec.describe RuboCop::Server::Core do
  subject(:core) { described_class.new }

  describe '#accept_connection' do
    let(:server) { instance_double(TCPServer) }
    let(:client) { instance_double(TCPSocket) }

    before do
      core.instance_variable_set(:@server, server)
      allow(server).to receive(:wait_readable).and_return(server)
    end

    def socket_error(errno)
      Socket::Option.int(:INET, :SOCKET, :ERROR, errno)
    end

    it 'returns the accepted connection' do
      allow(server).to receive(:accept_nonblock).and_return(client)

      expect(core.send(:accept_connection)).to be(client)
    end

    it 'keeps waiting when a client goes away before its connection is accepted' do
      attempts = [-> { raise IO::EAGAINWaitReadable }, -> { client }]
      allow(server).to receive(:accept_nonblock) { attempts.shift.call }
      allow(server).to receive(:getsockopt).with(Socket::SOL_SOCKET, Socket::SO_ERROR)
                                           .and_return(socket_error(0))

      expect(server).to receive(:wait_readable).twice
      expect(core.send(:accept_connection)).to be(client)
    end

    it 'returns nil and warns when the listening socket has failed' do
      # On macOS a defunct listening socket polls as readable, accept(2) fails with EAGAIN,
      # and the socket reports EBADF as its pending error.
      allow(server).to receive(:accept_nonblock).and_raise(IO::EAGAINWaitReadable)
      allow(server).to receive(:getsockopt).with(Socket::SOL_SOCKET, Socket::SO_ERROR)
                                           .and_return(socket_error(Errno::EBADF::Errno))

      expect { expect(core.send(:accept_connection)).to be_nil }
        .to output(/RuboCop server stopped: its listening socket failed \(Bad file descriptor\)/)
        .to_stderr
    end
  end
end
